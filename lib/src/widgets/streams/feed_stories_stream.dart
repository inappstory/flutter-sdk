import 'dart:async';
import 'dart:developer';

import 'package:flutter/widgets.dart';

import '../../../inappstory_plugin.dart';
import '../../data/favorite_from_dto.dart';
import '../../data/story_from_pigeon_dto.dart';
import '../../generated/pigeon_generated.g.dart'
    show
        IASStoryListHostApi,
        StoryAPIDataDto,
        StoryFavoriteItemAPIDataDto;
import '../../ias_story_list_host_api_decorator.dart';
import '../../in_app_story_api_list_subscriber_flutter_api_observable.dart';
import 'stories_stream.dart';

typedef FeedFavoritesWidgetBuilder = FeedFavoritesWidget Function(
    Iterable<FeedFavorite> favorites);

typedef FeedFavoriteWidgetBuilder = Widget Function(FeedFavorite);

abstract class FeedFavoritesWidget implements Widget {
  Iterable<FeedFavorite> get favorites;

  FeedFavoriteWidgetBuilder get feedFavoriteWidgetBuilder;
}

class FeedStoriesStream extends StoriesStream {
  FeedStoriesStream({
    required super.feed,
    required super.storyWidgetBuilder,
    required super.uniqueId,
    this.feedDecorator,
    super.feedController,
    this.feedFavoritesWidgetBuilder,
    this.onStoriesLoaded,
    this.onScrollToStory,
    this.onStoriesLoadError,
  }) : super(
          observableStoryList:
              InAppStoryAPIListSubscriberFlutterApiObservable(uniqueId),
          iasStoryListHostApi: IASStoryListHostApiDecorator(
              IASStoryListHostApi(messageChannelSuffix: uniqueId)),
          storyDecorator: feedDecorator ?? FeedStoryDecorator(),
        );

  final FeedFavoritesWidgetBuilder? feedFavoritesWidgetBuilder;

  final FeedStoryDecorator? feedDecorator;

  final Function(int size, String feed)? onStoriesLoaded;

  Iterable<FavoriteFromDto> favorites = [];

  final _favoritesStreamController = StreamController<List<FavoriteFromDto>>();

  final Function(int index, StoryFromPigeonDto story)? onScrollToStory;

  Function(String? reason)? onStoriesLoadError;

  Iterable<Widget> combineStoriesAndFavorites() {
    final feedFavoritesWidgetBuilder = this.feedFavoritesWidgetBuilder;

    return [
      ...stories.map(createWidgetFromStory),
      if (feedFavoritesWidgetBuilder != null && favorites.isNotEmpty)
        BaseFeedFavoritesWidget(
          favorites.take(4),
          feed,
          iasStoryListHostApi,
          feedFavoritesWidgetBuilder,
          aspectRatio: feedDecorator?.favouriteAspectRatio,
        ),
    ];
  }

  @override
  Future<void> updateStoriesData(List<StoryAPIDataDto?> list) async {
    disarmLoadWatchdog();
    stories = list
        .whereType<StoryAPIDataDto>()
        .map(createStoryFromDto)
        .toList(growable: false);

    controller.add(combineStoriesAndFavorites());
  }

  @override
  Future<void> updateStoryData(StoryAPIDataDto storyData) async {
    try {
      final story = stories
          .where((element) => element.dto.id == storyData.id)
          .firstOrNull;
      story?.updateStoryData(storyData);

      controller.add(combineStoriesAndFavorites());
    } catch (e) {
      log('[InAppStory]: Error updating story data: $e');
    }
  }

  @override
  Future<void> updateFavoriteStoriesData(List<StoryFavoriteItemAPIDataDto?> list) async {
    favorites =
        list.whereType<StoryFavoriteItemAPIDataDto>().map(FavoriteFromDto.new);

    _favoritesStreamController.add(List.from(favorites));
    controller.add(combineStoriesAndFavorites());
  }

  @override
  Future<void> storiesLoaded(int size, String feed) async {
    disarmLoadWatchdog();
    onStoriesLoaded?.call(size, feed);
  }

  @override
  Future<void> storiesUpdateFailure(String feed, String? reason) async {
    if (feed != this.feed) return;
    disarmLoadWatchdog();
    onStoriesLoadError?.call(reason);
    controller.addError(Exception('loadListError feed: $feed'));
  }

  @override
  Future<void> scrollToStory(int id, String feed, String uniqueId) async {
    if (uniqueId != this.uniqueId) {
      return;
    }
    try {
      var index = stories.indexWhere((element) => element.id == id);
      if (index == -1) {
        if (id < 0 || id >= stories.length) {
          log('[InAppStory]: Cannot scroll to story $id: not found in feed $feed');
          return;
        }
        index = id;
      }
      onScrollToStory?.call(index, stories[index]);
    } on Exception catch (e) {
      log(e.toString());
    }
  }

  void dispose() {
    disarmLoadWatchdog();
    feedController = null;
    _favoritesStreamController.close();
  }
}
