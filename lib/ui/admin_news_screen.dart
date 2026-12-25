import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../models/news_post.dart';
import '../repositories/news_repository.dart';
import '../repositories/places_repository.dart';
import 'cart_refresh.dart';
import 'admin_widgets.dart';
import 'form_widgets.dart';
import 'skeleton.dart';
import 'theme.dart';
import 'widgets.dart';

/// Administrator: write, edit, publish, hide and delete the posts shown in News, and approve
/// the deals restaurant owners send (they arrive hidden, tagged 🏷️ "waiting for approval").
class AdminNewsScreen extends StatefulWidget {
  const AdminNewsScreen({super.key, this.initialTab = 0});

  /// 0 published, 1 hidden.
  final int initialTab;

  @override
  State<AdminNewsScreen> createState() => _AdminNewsScreenState();
}

class _AdminNewsScreenState extends State<AdminNewsScreen> {
  final _repo = NewsRepository.instance;
  List<NewsPost>? _all;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final posts = await _repo.all();
      if (!mounted) return;
      setState(() {
        _all = posts;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _edit([NewsPost? existing]) async {
    final result = await showDialog<(NewsPost, PickedPhoto?)>(
      context: context,
      builder: (_) => _NewsPostDialog(existing: existing),
    );
    if (result == null || !mounted) return;
    final (post, photo) = result;
    if (photo != null) toast(context, tr('Uploading photo…'));
    await runAdminChange(context, () => _repo.save(post, newPhoto: photo?.file), done: tr('Post saved'), then: _load);
  }

  void _toggle(NewsPost p, bool on) => runAdminChange(context, () => _repo.setPublished(p.newsId, on),
      done: on ? tr('Post shown') : tr('Post hidden'), then: _load);

  Future<void> _delete(NewsPost p) async {
    if (!await confirmDelete(context, tr('Delete post?'), trf('“{title}” will be removed from News permanently.', {'title': p.title}))) return;
    if (mounted) await runAdminChange(context, () => _repo.delete(p.newsId), done: tr('Post deleted'), then: _load);
  }

  Widget _list(bool published) {
    final all = _all;
    if (_error != null && all == null) {
      return StateMessage.error(_error!, () {
        setState(() => _error = null);
        _load();
      });
    }
    if (all == null) return const Skeleton(SkeletonKind.rows);
    final posts = all.where((p) => p.isPublished == published).toList();
    return CartRefresh(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.only(top: 8, bottom: 96), children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 8),
          child: Text(
              tr('Posts appear in everyone’s News (or only in the chosen city). Use the switch to hide a post '
              'without deleting it.'),
              style: TextStyle(color: AppColors.textSecondary)),
        ),
        if (posts.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Text(published ? tr('No published posts.') : tr('No hidden posts.'),
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
          ),
        for (final p in posts)
          AdminRowCard(
            icon: p.fromOwner ? '🏷️' : '📰',
            title: p.title,
            subtitle: adminNewsSubtitle(p),
            detail: p.body.length > 120 ? '${p.body.substring(0, 120)}…' : p.body,
            switchOn: p.isPublished,
            onToggle: (on) => _toggle(p, on),
            onTap: () => _edit(p),
            onDelete: () => _delete(p),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = _all ?? const <NewsPost>[];
    final waiting = all.where((p) => p.fromOwner && !p.isPublished).length;
    return DefaultTabController(
      length: 2,
      initialIndex: widget.initialTab.clamp(0, 1),
      child: Scaffold(
        appBar: GradientAppBar(
          title: Text(tr('News posts')),
          bottom: TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [
              Tab(text: tr('Published')),
              Tab(text: waiting > 0 ? trf('Hidden ({n} 🏷️)', {'n': waiting}) : tr('Hidden')),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _edit(), icon: const Icon(Icons.edit_outlined), label: Text(tr('Write a post'))),
        body: TabBarView(children: [_list(true), _list(false)]),
      ),
    );
  }
}

/// "`when` · `city` · 🏷️ From `restaurant` · waiting for approval".
String adminNewsSubtitle(NewsPost p, [DateTime? now]) {
  var s = NewsFeed.meta(p, now);
  if (p.fromOwner) {
    s += ' · ${trf('🏷️ From {restaurant}', {'restaurant': p.restaurantName ?? ''})}';
    if (!p.isPublished) s += ' · ${tr('waiting for approval')}';
  }
  return s;
}

/// Write or edit a post: title, text, city, optional photo, shown or hidden.
class _NewsPostDialog extends StatefulWidget {
  const _NewsPostDialog({this.existing});
  final NewsPost? existing;

  @override
  State<_NewsPostDialog> createState() => _NewsPostDialogState();
}

class _NewsPostDialogState extends State<_NewsPostDialog> {
  static const _allCities = 'All cities';

  late final _title = TextEditingController(text: widget.existing?.title);
  late final _body = TextEditingController(text: widget.existing?.body);
  late bool _published = widget.existing?.isPublished ?? true;
  late String? _imageUrl = widget.existing?.imageUrl;
  PickedPhoto? _photo;
  late final List<City> _cities = CityRepository.instance.supportedCities;
  late String? _cityId = widget.existing?.cityId;
  bool _submitted = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final p = await pickPhoto(context, maxSide: 1280);
    if (p != null && mounted) setState(() => _photo = p);
  }

  void _save() {
    final t = _title.text.trim(), b = _body.text.trim();
    setState(() => _submitted = true);
    if (t.length < NewsPost.minTitle || b.isEmpty) return;
    final p = widget.existing?.copy() ?? NewsPost();
    p
      ..title = t
      ..body = b
      ..isPublished = _published
      ..imageUrl = _imageUrl;
    City? city;
    for (final c in _cities) {
      if (c.cityId == _cityId) city = c;
    }
    // A city that is no longer served keeps its stored name.
    p.cityId = _cityId;
    p.cityName = _cityId == null ? null : (city?.cityName ?? widget.existing?.cityName);
    Navigator.pop(context, (p, _photo));
  }

  @override
  Widget build(BuildContext context) {
    final t = _title.text.trim(), b = _body.text.trim();
    final labels = <String?, String>{null: tr(_allCities), for (final c in _cities) c.cityId: c.cityName};
    if (_cityId != null && !labels.containsKey(_cityId)) labels[_cityId] = widget.existing?.cityName ?? _cityId!;
    final hasPhoto = _photo != null || _imageUrl != null;
    return AlertDialog(
      title: Text(widget.existing == null ? tr('Write a post') : tr('Edit post')),
      content: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (widget.existing?.fromOwner == true)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(trf('🏷️ Deal from {restaurant}', {'restaurant': widget.existing!.restaurantName ?? ''}),
                  style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600)),
            ),
          TextField(
            controller: _title,
            maxLength: NewsPost.maxTitle,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
                labelText: tr('Title'),
                border: const OutlineInputBorder(),
                errorText: _submitted && t.length < NewsPost.minTitle ? tr('Please write a title') : null),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _body,
            maxLength: NewsPost.maxBody,
            minLines: 3,
            maxLines: 8,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
                labelText: tr('Text'),
                border: const OutlineInputBorder(),
                errorText: _submitted && b.isEmpty ? tr('Please write the text') : null),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String?>(
            initialValue: _cityId,
            isExpanded: true,
            decoration: InputDecoration(labelText: tr('Show in'), border: const OutlineInputBorder()),
            items: [for (final e in labels.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: (v) => setState(() => _cityId = v),
          ),
          const SizedBox(height: 12),
          if (hasPhoto)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: _photo != null
                    ? Image.memory(_photo!.bytes, fit: BoxFit.cover)
                    : Image.network(_imageUrl!,
                        fit: BoxFit.cover, errorBuilder: (_, _, _) => Container(color: AppColors.surfaceVariant)),
              ),
            ),
          Row(children: [
            TextButton.icon(
                onPressed: _pick, icon: const Icon(Icons.add_photo_alternate_outlined), label: OneLineText(tr('Add photo'))),
            if (hasPhoto)
              TextButton(
                onPressed: () => setState(() {
                  _photo = null;
                  _imageUrl = null;
                }),
                child: OneLineText(tr('Remove')),
              ),
          ]),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr('Show in News')),
            value: _published,
            onChanged: (v) => setState(() => _published = v),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: OneLineText(tr('Cancel'))),
        FilledButton(onPressed: _save, child: OneLineText(tr('Save'))),
      ],
    );
  }
}
