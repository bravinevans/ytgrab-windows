import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'models/download_progress.dart';
import 'models/download_settings.dart';
import 'services/download_service.dart';
import 'services/url_classifier.dart';

void main() {
  runApp(const YtGrabApp());
}

const bg = Color(0xFF101114);
const surface = Color(0xFF17191E);
const elevated = Color(0xFF1E2128);
const border = Color(0xFF292D35);
const accent = Color(0xFF6395FF);
const muted = Color(0xFF858B99);
const white = Color(0xFFF1F3F7);

class YtGrabApp extends StatelessWidget {
  const YtGrabApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ytgrab',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: bg,
        fontFamily: 'Inter',
        colorScheme: const ColorScheme.dark(primary: accent, surface: surface),
        useMaterial3: true,
      ),
      home: const Dashboard(),
    );
  }
}

enum QueueItemState {
  queued,
  preparing,
  downloading,
  waiting,
  extracting,
  completed,
  failed,
  cancelled,
}

String _urlHost(String value) {
  final candidate = value.contains('://') ? value : 'https://$value';
  final uri = Uri.tryParse(candidate);

  if (uri != null && uri.host.isNotEmpty) {
    return uri.host;
  }

  return value;
}

class DownloadItem {
  DownloadItem(this.url) : title = _urlHost(url);

  final String url;
  final String title;

  QueueItemState state = QueueItemState.queued;
  String message = 'Waiting in queue';
  double? percentage;
  int? currentItem;
  int? totalItems;
}

class Dashboard extends StatefulWidget {
  const Dashboard({super.key});

  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  final controller = TextEditingController();
  final focusNode = FocusNode();
  final downloads = <DownloadItem>[];
  final downloadService = DownloadService();

  DownloadFormat selectedFormat = DownloadFormat.mp3;
  int maxItems = 30;

  bool _queueRunning = false;
  bool _queueCancelled = false;

  int selectedPage = 0;

  final pages = ['Overview', 'Downloads', 'History', 'Settings'];
  final icons = [
    Icons.grid_view_rounded,
    Icons.download_rounded,
    Icons.history_rounded,
    Icons.settings_outlined,
  ];

  void addDownload() {
    final lines = controller.text
        .split(RegExp(r'[\n\r]+'))
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList();

    if (lines.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid URL first.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final valid = <String>[];
    var invalidCount = 0;

    for (final line in lines) {
      try {
        classifyUrl(line);
        valid.add(line);
      } catch (_) {
        invalidCount++;
      }
    }

    if (valid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No valid HTTP or HTTPS links were found.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() {
      downloads.addAll(valid.map((url) => DownloadItem(url)));
      selectedPage = 1;
      controller.clear();
    });

    focusNode.unfocus();

    if (invalidCount > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Added ${valid.length} link(s). Skipped $invalidCount invalid link(s).',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }

    if (!_queueRunning) {
      unawaited(_processQueue());
    }
  }

  Future<void> _processQueue() async {
    if (_queueRunning) return;

    setState(() {
      _queueRunning = true;
      _queueCancelled = false;
    });

    try {
      while (!_queueCancelled) {
        DownloadItem? item;

        for (final candidate in downloads) {
          if (candidate.state == QueueItemState.queued) {
            item = candidate;
            break;
          }
        }

        if (item == null) break;

        final currentItem = item;

        setState(() {
          currentItem.state = QueueItemState.preparing;
          currentItem.message = 'Preparing download...';
          currentItem.percentage = null;
        });

        try {
          final result = await downloadService.download(
            url: currentItem.url,
            format: selectedFormat,
            maxItems: maxItems,
            onProgress: (progress) {
              _applyProgress(currentItem, progress);
            },
          );

          if (!mounted) return;

          setState(() {
            if (result.cancelled) {
              currentItem.state = QueueItemState.cancelled;
              currentItem.message = 'Download cancelled';
            } else if (result.succeeded) {
              currentItem.state = QueueItemState.completed;
              currentItem.percentage = 100;
              currentItem.message = 'Download completed';
            } else {
              currentItem.state = QueueItemState.failed;
              currentItem.message =
                  'yt-dlp exited with code ${result.exitCode}';
            }
          });

          if (result.cancelled) {
            _queueCancelled = true;
          }
        } catch (error) {
          if (!mounted) return;

          setState(() {
            currentItem.state = QueueItemState.failed;
            currentItem.message = error.toString();
          });
        }
      }
    } finally {
      _queueRunning = false;

      if (mounted) {
        setState(() {});
      }
    }
  }

  void _applyProgress(DownloadItem item, DownloadProgress progress) {
    if (!mounted) return;

    setState(() {
      item.message = progress.message;
      item.percentage = progress.percentage ?? item.percentage;
      item.currentItem = progress.currentItem ?? item.currentItem;
      item.totalItems = progress.totalItems ?? item.totalItems;

      switch (progress.status) {
        case DownloadStatus.preparing:
          if (item.state == QueueItemState.queued) {
            item.state = QueueItemState.preparing;
          }
          break;
        case DownloadStatus.downloading:
          item.state = QueueItemState.downloading;
          break;
        case DownloadStatus.waiting:
          item.state = QueueItemState.waiting;
          break;
        case DownloadStatus.extracting:
        case DownloadStatus.finished:
          item.state = QueueItemState.extracting;
          break;
        case DownloadStatus.warning:
        case DownloadStatus.error:
          break;
      }
    });
  }

  void _cancelQueue() {
    if (!_queueRunning) return;

    _queueCancelled = true;
    downloadService.cancel();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Cancelling the current download...'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String _formatLabel(DownloadFormat format) {
    switch (format) {
      case DownloadFormat.mp3:
        return 'MP3';
      case DownloadFormat.m4a:
        return 'M4A';
      case DownloadFormat.flac:
        return 'FLAC';
      case DownloadFormat.mp4:
        return 'MP4 · 1080p';
      case DownloadFormat.mkv:
        return 'MKV';
    }
  }

  String _statusLabel(DownloadItem item) {
    switch (item.state) {
      case QueueItemState.queued:
        return 'Queued';
      case QueueItemState.preparing:
        return 'Preparing';
      case QueueItemState.downloading:
        return item.percentage == null
            ? 'Downloading'
            : '${item.percentage!.toStringAsFixed(1)}%';
      case QueueItemState.waiting:
        return 'Waiting';
      case QueueItemState.extracting:
        return 'Processing';
      case QueueItemState.completed:
        return 'Completed';
      case QueueItemState.failed:
        return 'Failed';
      case QueueItemState.cancelled:
        return 'Cancelled';
    }
  }

  Color _statusColor(DownloadItem item) {
    switch (item.state) {
      case QueueItemState.completed:
        return const Color(0xFF55C69A);
      case QueueItemState.failed:
        return const Color(0xFFFF7777);
      case QueueItemState.downloading:
      case QueueItemState.extracting:
        return accent;
      default:
        return muted;
    }
  }

  @override
  void dispose() {
    controller.dispose();
    focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          sidebar(),
          Expanded(
            child: Column(
              children: [
                topBar(),
                Expanded(
                  child: selectedPage == 0
                      ? overview()
                      : selectedPage == 1
                      ? downloadsPage()
                      : selectedPage == 2
                      ? historyPage()
                      : settingsPage(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget sidebar() {
    return Container(
      width: 224,
      decoration: const BoxDecoration(
        color: surface,
        border: Border(right: BorderSide(color: border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(23, 29, 20, 38),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.download_rounded,
                    color: Colors.white,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 11),
                const Text(
                  'ytgrab',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                    color: white,
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(left: 23, bottom: 12),
            child: Text(
              'WORKSPACE',
              style: TextStyle(
                color: muted,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.5,
              ),
            ),
          ),
          for (int i = 0; i < pages.length; i++) sidebarItem(i),
          const Spacer(),
          Container(
            margin: const EdgeInsets.all(14),
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: elevated,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: border),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.bolt_rounded, color: accent, size: 17),
                    SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'Built for speed',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 7),
                Text(
                  'Your media, your library.',
                  style: TextStyle(color: muted, fontSize: 11),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(23, 0, 20, 20),
            child: Text(
              'YTGRAB  ·  2.0',
              style: TextStyle(color: muted, fontSize: 10, letterSpacing: 1),
            ),
          ),
        ],
      ),
    );
  }

  Widget sidebarItem(int index) {
    final active = selectedPage == index;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 2),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => setState(() => selectedPage = index),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: active ? const Color(0xFF252E40) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(icons[index], size: 18, color: active ? accent : muted),
              const SizedBox(width: 12),
              Text(
                pages[index],
                style: TextStyle(
                  color: active ? white : muted,
                  fontSize: 13,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
              if (index == 1 && downloads.isNotEmpty) ...[
                const Spacer(),
                Text(
                  '${downloads.length}',
                  style: const TextStyle(color: accent, fontSize: 11),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget topBar() {
    return Container(
      height: 66,
      padding: const EdgeInsets.symmetric(horizontal: 30),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: border)),
      ),
      child: Row(
        children: [
          Text(
            pages[selectedPage],
            style: const TextStyle(
              fontSize: 13,
              color: muted,
              fontWeight: FontWeight.w500,
            ),
          ),
          const Spacer(),
          const Icon(Icons.circle, color: Color(0xFF55C69A), size: 8),
          const SizedBox(width: 8),
          Text(
            _queueRunning ? 'Engine active' : 'Ready',
            style: const TextStyle(color: muted, fontSize: 11),
          ),
          const SizedBox(width: 23),
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: elevated,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.person_outline, size: 17, color: muted),
          ),
        ],
      ),
    );
  }

  Widget overview() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(42, 39, 42, 40),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1050),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Your media workspace',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -1.1,
                  color: white,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Download and organize media from across the web.',
                style: TextStyle(color: muted, fontSize: 13),
              ),
              const SizedBox(height: 35),
              downloadInput(),
              const SizedBox(height: 38),
              Row(
                children: [
                  const Text(
                    'Recent downloads',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: white,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => setState(() => selectedPage = 2),
                    child: const Text(
                      'View history',
                      style: TextStyle(color: accent, fontSize: 12),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (downloads.isEmpty)
                emptyState()
              else
                ...downloads.reversed.take(4).map(recentItem),
              const SizedBox(height: 36),
              const Text(
                'SUPPORTED PLATFORMS',
                style: TextStyle(
                  color: muted,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 15),
              Wrap(
                spacing: 9,
                runSpacing: 9,
                children: [
                  'YouTube',
                  'Instagram',
                  'TikTok',
                  'X',
                  'Facebook',
                  'Reddit',
                  'SoundCloud',
                  'Twitch',
                  'Vimeo',
                  'Bandcamp',
                ].map(platformChip).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget downloadInput() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: surface,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'New download',
            style: TextStyle(
              color: white,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 7),
          const Text(
            'Paste a media link or multiple links, one per line.',
            style: TextStyle(color: muted, fontSize: 12),
          ),
          const SizedBox(height: 17),
          Container(
            decoration: BoxDecoration(
              color: bg,
              border: Border.all(color: border),
              borderRadius: BorderRadius.circular(9),
            ),
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              maxLines: 3,
              minLines: 2,
              style: const TextStyle(color: white, fontSize: 13),
              decoration: const InputDecoration(
                hintText: 'https://www.youtube.com/watch?v=...',
                hintStyle: TextStyle(color: Color(0xFF646B78)),
                contentPadding: EdgeInsets.all(16),
                border: InputBorder.none,
              ),
            ),
          ),
          const SizedBox(height: 13),
          Row(
            children: [
              const Text(
                'Format',
                style: TextStyle(
                  color: muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 12),
              DropdownButtonHideUnderline(
                child: DropdownButton<DownloadFormat>(
                  value: selectedFormat,
                  dropdownColor: elevated,
                  style: const TextStyle(color: white, fontSize: 12),
                  items: DownloadFormat.values.map((format) {
                    return DropdownMenuItem(
                      value: format,
                      child: Text(_formatLabel(format)),
                    );
                  }).toList(),
                  onChanged: _queueRunning
                      ? null
                      : (format) {
                          if (format != null) {
                            setState(() => selectedFormat = format);
                          }
                        },
                ),
              ),
              const Spacer(),
              Text(
                maxItems == 0 ? 'Unlimited playlist items' : 'Limit: $maxItems',
                style: const TextStyle(color: muted, fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 620;

              final hint = Row(
                children: [
                  const Icon(Icons.info_outline, color: muted, size: 15),
                  const SizedBox(width: 7),
                  const Expanded(
                    child: Text(
                      'Platform and format detection will be automatic.',
                      style: TextStyle(color: muted, fontSize: 11),
                    ),
                  ),
                ],
              );

              final button = FilledButton.icon(
                onPressed: addDownload,
                icon: const Icon(Icons.arrow_downward_rounded, size: 16),
                label: const Text('Add to queue'),
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 17,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              );

              if (compact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    hint,
                    const SizedBox(height: 14),
                    Align(alignment: Alignment.centerRight, child: button),
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: hint),
                  const SizedBox(width: 16),
                  button,
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget emptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 35),
      decoration: BoxDecoration(
        color: surface,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(11),
      ),
      child: const Column(
        children: [
          Icon(Icons.inbox_outlined, size: 29, color: muted),
          SizedBox(height: 10),
          Text(
            'Nothing here yet',
            style: TextStyle(
              color: white,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: 5),
          Text(
            'Your downloads will appear here.',
            style: TextStyle(color: muted, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget recentItem(DownloadItem item) {
    final active =
        item.state == QueueItemState.downloading ||
        item.state == QueueItemState.extracting ||
        item.state == QueueItemState.waiting ||
        item.state == QueueItemState.preparing;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surface,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        children: [
          Icon(
            item.state == QueueItemState.completed
                ? Icons.check_circle_outline_rounded
                : item.state == QueueItemState.failed
                ? Icons.error_outline_rounded
                : Icons.link_rounded,
            color: _statusColor(item),
            size: 19,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: const TextStyle(color: white, fontSize: 12),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  item.message,
                  style: const TextStyle(color: muted, fontSize: 10),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _statusLabel(item),
                style: TextStyle(
                  color: _statusColor(item),
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (active) ...[
                const SizedBox(height: 7),
                SizedBox(
                  width: 78,
                  child: LinearProgressIndicator(
                    value: item.percentage == null
                        ? null
                        : (item.percentage! / 100).clamp(0.0, 1.0),
                    minHeight: 3,
                    backgroundColor: border,
                    color: accent,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget platformChip(String name) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      decoration: BoxDecoration(
        color: surface,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(name, style: const TextStyle(color: muted, fontSize: 11)),
    );
  }

  Widget downloadsPage() {
    return Padding(
      padding: const EdgeInsets.all(38),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Download queue',
                  style: TextStyle(
                    color: white,
                    fontSize: 25,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.7,
                  ),
                ),
              ),
              if (_queueRunning)
                TextButton.icon(
                  onPressed: _cancelQueue,
                  icon: const Icon(Icons.stop_circle_outlined, size: 17),
                  label: const Text('Cancel queue'),
                  style: TextButton.styleFrom(foregroundColor: muted),
                ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Downloads run one at a time. New links can be added while the queue is running.',
            style: TextStyle(color: muted, fontSize: 13),
          ),
          const SizedBox(height: 25),
          Expanded(
            child: downloads.isEmpty
                ? emptyState()
                : ListView.separated(
                    itemCount: downloads.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 9),
                    itemBuilder: (context, index) {
                      final item = downloads[downloads.length - index - 1];
                      return recentItem(item);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget historyPage() {
    final history = downloads
        .where((item) {
          return item.state == QueueItemState.completed ||
              item.state == QueueItemState.failed ||
              item.state == QueueItemState.cancelled;
        })
        .toList()
        .reversed
        .toList();

    return Padding(
      padding: const EdgeInsets.all(38),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Download history',
            style: TextStyle(
              color: white,
              fontSize: 25,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Completed, failed and cancelled downloads from this session.',
            style: TextStyle(color: muted, fontSize: 13),
          ),
          const SizedBox(height: 25),
          Expanded(
            child: history.isEmpty
                ? emptyState()
                : ListView(children: history.map(recentItem).toList()),
          ),
        ],
      ),
    );
  }

  Widget settingsPage() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(38),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Settings',
              style: TextStyle(
                color: white,
                fontSize: 25,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Configure your download defaults.',
              style: TextStyle(color: muted, fontSize: 13),
            ),
            const SizedBox(height: 30),
            const Text(
              'DOWNLOADS',
              style: TextStyle(
                color: muted,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: surface,
                border: Border.all(color: border),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Default format',
                    style: TextStyle(color: white, fontSize: 12),
                  ),
                  DropdownButton<DownloadFormat>(
                    value: selectedFormat,
                    dropdownColor: elevated,
                    style: const TextStyle(color: white, fontSize: 13),
                    items: DownloadFormat.values.map((format) {
                      return DropdownMenuItem(
                        value: format,
                        child: Text(_formatLabel(format)),
                      );
                    }).toList(),
                    onChanged: _queueRunning
                        ? null
                        : (format) {
                            if (format != null) {
                              setState(() => selectedFormat = format);
                            }
                          },
                  ),
                  const Divider(color: border, height: 25),
                  const Text(
                    'Maximum playlist items',
                    style: TextStyle(color: white, fontSize: 12),
                  ),
                  DropdownButton<int>(
                    value: maxItems,
                    dropdownColor: elevated,
                    style: const TextStyle(color: white, fontSize: 13),
                    items: const [10, 30, 50, 100, 0].map((value) {
                      return DropdownMenuItem(
                        value: value,
                        child: Text(value == 0 ? 'Unlimited' : '$value items'),
                      );
                    }).toList(),
                    onChanged: _queueRunning
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() => maxItems = value);
                            }
                          },
                  ),
                  const Divider(color: border, height: 25),
                  const Text(
                    'Save location',
                    style: TextStyle(color: white, fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  SelectableText(
                    downloadService.defaultOutputDirectory,
                    style: const TextStyle(color: muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 25),
            const Text(
              'DOWNLOAD ENGINE',
              style: TextStyle(
                color: muted,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: surface,
                border: Border.all(color: border),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'yt-dlp, FFmpeg and FFprobe',
                    style: TextStyle(color: white, fontSize: 13),
                  ),
                  SizedBox(height: 7),
                  Text(
                    'The app checks its bundled tools folder first, then searches the system PATH. Browser cookies are not accessed unless explicitly enabled in the download settings.',
                    style: TextStyle(color: muted, fontSize: 12, height: 1.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
