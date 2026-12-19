import 'novel.dart';

class HomeData {
  final List<Novel> recentlyUpdateTranslated;
  final List<Novel> recentlyUpdateOriginal;
  final List<Novel> recentlyUpdateTranslatedR18;
  final List<Novel> recentlyUpdateOriginalR18;
  final List<Novel> recommendations;

  const HomeData({
    required this.recentlyUpdateTranslated,
    required this.recentlyUpdateOriginal,
    required this.recentlyUpdateTranslatedR18,
    required this.recentlyUpdateOriginalR18,
    required this.recommendations,
  });

  factory HomeData.empty() => const HomeData(
        recentlyUpdateTranslated: [],
        recentlyUpdateOriginal: [],
        recentlyUpdateTranslatedR18: [],
        recentlyUpdateOriginalR18: [],
        recommendations: [],
      );

  List<Novel> get combined => [
        ...recentlyUpdateTranslated,
        ...recentlyUpdateOriginal,
        ...recentlyUpdateTranslatedR18,
        ...recentlyUpdateOriginalR18,
        ...recommendations,
      ];
}
