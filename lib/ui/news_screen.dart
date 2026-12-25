import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/news_post.dart';
import '../notifications/update_checks.dart';
import '../repositories/backend.dart';
import '../repositories/news_repository.dart';
import '../repositories/selected_city.dart';
import 'cart_refresh.dart';
import 'restaurant_details_screen.dart';
import 'skeleton.dart';
import 'theme.dart';
import 'widgets.dart';

/// News & deals: announcements and deals for the user's city (or all cities), newest first.
/// Opened from the news button on Home.
class NewsScreen extends StatefulWidget {
  const NewsScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => const NewsScreen()));

  @override
  State<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends State<NewsScreen> {
  List<NewsPost>? _posts;
  Object? _error;
  final _expanded = <String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final posts = await NewsRepository.instance.news(SelectedCity.instance.city?.cityId);
      // Seen here: no notification for these posts later.
      NewsSeen.markKnown(posts);
      if (!mounted) return;
      setState(() {
        _posts = posts;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final city = SelectedCity.instance.city;
    final posts = _posts;
    Widget body;
    if (_error != null && posts == null) {
      body = _error is NotConfiguredException
          ? StateMessage(
              icon: Icons.newspaper,
              title: tr('No news yet'),
              body: tr('This build isn’t connected to Firebase, so news can’t be loaded.'))
          : StateMessage(
              icon: Icons.cloud_off,
              title: tr('Couldn’t load news'),
              body: tr('Please check your internet connection and try again.'),
              action: tr('Try again'),
              onAction: () {
                setState(() => _error = null);
                _load();
              });
    } else if (posts == null) {
      body = const Skeleton(SkeletonKind.news);
    } else {
      body = CartRefresh(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 24), children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
            child: Text(trf('Updates for {city}', {'city': city?.cityName ?? tr('All Pakistan')}),
                style: TextStyle(color: AppColors.textSecondary)),
          ),
          if (posts.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 48),
              child: StateMessage(
                  icon: Icons.newspaper,
                  title: tr('No news yet'),
                  body: tr('Announcements and deals for your city will appear here.')),
            ),
          for (final p in posts)
            NewsCard(
              post: p,
              expanded: _expanded.contains(p.newsId),
              onTap: () => setState(() => _expanded.contains(p.newsId)
                  ? _expanded.remove(p.newsId)
                  : _expanded.add(p.newsId)),
            ),
        ]),
      );
    }
    return Scaffold(appBar: GradientAppBar(title: Text(tr('News & deals'))), body: body);
  }
}

/// One post: optional photo, date and city, title, text (tap to read all), and a button to the
/// restaurant for a restaurant's own deal.
class NewsCard extends StatelessWidget {
  const NewsCard({super.key, required this.post, this.expanded = false, this.onTap});

  final NewsPost post;
  final bool expanded;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = post;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (notBlank(p.imageUrl))
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Image.network(p.imageUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(color: AppColors.surfaceVariant)),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(NewsFeed.meta(p), style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
              const SizedBox(height: 4),
              Text(p.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              if (p.body.isNotEmpty) ...[
                const SizedBox(height: 6),
                LayoutBuilder(builder: (context, constraints) {
                  final style = DefaultTextStyle.of(context).style;
                  final painter = TextPainter(
                    text: TextSpan(text: p.body, style: style),
                    maxLines: 4,
                    textDirection: Directionality.of(context),
                    textScaler: MediaQuery.textScalerOf(context),
                  )..layout(maxWidth: constraints.maxWidth);
                  final cut = painter.didExceedMaxLines;
                  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.body,
                        maxLines: expanded ? null : 4, overflow: expanded ? null : TextOverflow.ellipsis),
                    if (cut && !expanded)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(tr('Read more'),
                            style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600)),
                      ),
                  ]);
                }),
              ],
              if (p.hasRestaurant)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: OutlinedButton.icon(
                    onPressed: () => RestaurantDetailsScreen.open(context, p.restaurantId!),
                    icon: const Icon(Icons.storefront_outlined, size: 18),
                    label: OneLineText(trf('View {restaurant}', {'restaurant': p.restaurantName ?? ''})),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}
