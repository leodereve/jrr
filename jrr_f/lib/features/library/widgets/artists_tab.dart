import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_view.dart';
import '../../../shared/widgets/scroll_chrome_listener.dart';
import '../data/models/album.dart';
import '../providers/library_providers.dart';
import 'library_item_tile.dart';

@RoutePage()
class ArtistsTabScreen extends ConsumerStatefulWidget {
  const ArtistsTabScreen({super.key});

  @override
  ConsumerState<ArtistsTabScreen> createState() => _ArtistsTabScreenState();
}

class _ArtistsTabScreenState extends ConsumerState<ArtistsTabScreen> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      setState(() => _query = value.trim());
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _controller.clear();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    final artistsState = ref.watch(artistsProvider);

    return artistsState.when(
      loading: () => const LoadingView(),
      error: (e, _) =>
          ErrorView(error: e, onRetry: () => ref.invalidate(artistsProvider)),
      data: (artists) {
        final filteredArtists = _query.isEmpty
            ? artists
            : artists
                .where((a) => a.toLowerCase().contains(_query.toLowerCase()))
                .toList();

        return ScrollChromeListener(
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 8, 16, 0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      GestureDetector(
                        onTap: () => ref.invalidate(artistsProvider),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(color: AppColors.line2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'Refresh',
                            style: AppTextStyles.accentSmall,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                  child: TextField(
                    controller: _controller,
                    decoration: InputDecoration(
                      hintText: 'Search artists, albums, tracks…',
                      prefixIcon: const Icon(Icons.search, size: 18),
                      suffixIcon: _controller.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: _clearSearch,
                            )
                          : null,
                      isDense: true,
                    ),
                    style: AppTextStyles.labelLarge,
                    onChanged: (v) {
                      setState(() {});
                      _onSearchChanged(v);
                    },
                  ),
                ),
              ),
              if (_query.isEmpty)
                ..._buildArtistSlivers(context, filteredArtists)
              else
                ..._buildGlobalSearchSlivers(context, ref, filteredArtists),
              const SliverPadding(padding: EdgeInsets.only(bottom: 16)),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _buildArtistSlivers(BuildContext context, List<String> artists) {
    if (artists.isEmpty) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Text('No matches', style: AppTextStyles.emptyState),
          ),
        ),
      ];
    }

    return [
      SliverList.builder(
        itemCount: artists.length,
        itemBuilder: (_, i) => _ArtistTile(artist: artists[i]),
      ),
    ];
  }

  List<Widget> _buildGlobalSearchSlivers(
    BuildContext context,
    WidgetRef ref,
    List<String> matchedArtists,
  ) {
    final searchState = ref.watch(librarySearchProvider(_query));

    return searchState.when(
      loading: () => const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(child: CircularProgressIndicator()),
          ),
        ),
      ],
      error: (e, _) => [
        SliverToBoxAdapter(
          child: ErrorView(
            error: e,
            onRetry: () => ref.invalidate(librarySearchProvider(_query)),
          ),
        ),
      ],
      data: (tracksResult) {
        final tracks = tracksResult.tracks;
        final albums = <Album>{
          for (final t in tracks)
            if (t.album.isNotEmpty) Album.fromTrack(t),
        }.toList();

        if (matchedArtists.isEmpty && albums.isEmpty && tracks.isEmpty) {
          return const [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Text('No matches', style: AppTextStyles.emptyState),
              ),
            ),
          ];
        }

        return [
          if (matchedArtists.isNotEmpty) ...[
            _SectionHeader(title: 'ARTISTS (${matchedArtists.length})'),
            SliverList.builder(
              itemCount: matchedArtists.length,
              itemBuilder: (_, i) => _ArtistTile(artist: matchedArtists[i]),
            ),
          ],
          if (albums.isNotEmpty) ...[
            _SectionHeader(title: 'ALBUMS (${albums.length})'),
            SliverList.builder(
              itemCount: albums.length,
              itemBuilder: (_, i) => _AlbumTile(album: albums[i]),
            ),
          ],
          if (tracks.isNotEmpty) ...[
            _SectionHeader(title: 'TRACKS (${tracks.length})'),
            SliverList.builder(
              itemCount: tracks.length,
              itemBuilder: (_, i) => LibraryItemTile(
                item: tracks[i],
                trackNumber: tracks[i].trackNumber > 0
                    ? tracks[i].trackNumber
                    : i + 1,
                collapsedByDefault: true,
              ),
            ),
          ],
        ];
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
        child: Text(title, style: AppTextStyles.sectionLabel),
      ),
    );
  }
}

class _ArtistTile extends StatelessWidget {
  final String artist;

  const _ArtistTile({required this.artist});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => context.router.push(ArtistAlbumsRoute(artist: artist)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.line)),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.bg3,
              ),
              alignment: Alignment.center,
              child: Text(
                artist.isNotEmpty ? artist[0].toUpperCase() : '?',
                style: AppTextStyles.avatarLetter,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(artist, style: AppTextStyles.itemTitle),
            ),
            const Icon(Icons.chevron_right, size: 18, color: AppColors.text3),
          ],
        ),
      ),
    );
  }
}

class _AlbumTile extends StatelessWidget {
  final Album album;

  const _AlbumTile({required this.album});

  @override
  Widget build(BuildContext context) {
    final subtitle = [
      album.albumArtist,
      if (album.date.isNotEmpty) album.date,
    ].where((s) => s.isNotEmpty).join(' · ');

    return GestureDetector(
      onTap: () => context.router.push(AlbumDetailRoute(album: album)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.line)),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: AppColors.bg3,
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.album_outlined,
                size: 22,
                color: AppColors.text3,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    album.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.itemTitle,
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.sectionLabel,
                    ),
                  ],
                ],
              ),
            ),
            const Icon(Icons.chevron_right, size: 18, color: AppColors.text3),
          ],
        ),
      ),
    );
  }
}
