import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/network/supabase_service.dart';
import '../../../../core/services/home_widget_service.dart';
import '../../../../core/sync/sync_manager.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../data/repositories/vault_repository.dart';
import '../../data/services/vault_platform_service.dart';
import '../../domain/models/vault_document.dart';

/// Cross-device private Document & PDF Vault UI (upload Resume/PDF on Laptop, open on Phone).
class VaultDocumentsView extends StatefulWidget {
  const VaultDocumentsView({super.key});

  @override
  State<VaultDocumentsView> createState() => _VaultDocumentsViewState();
}

class _VaultDocumentsViewState extends State<VaultDocumentsView> {
  String _selectedCategory = 'All';
  final TextEditingController _searchCtrl = TextEditingController();
  bool _busyUpload = false;
  String? _loadingDocId;

  int _lastSharedSeq = 0;

  @override
  void initState() {
    super.initState();
    if (sl.isRegistered<SyncManager>()) {
      sl<SyncManager>().dataRevision.addListener(_onRevision);
    }
    HomeWidgetService.pendingSharedVaultBatchNotifier.addListener(_onIncomingShare);
    WidgetsBinding.instance.addPostFrameCallback((_) => _consumePendingSharedFile());
  }

  void _onRevision() {
    if (mounted) setState(() {});
  }

  void _onIncomingShare() {
    if (mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _consumePendingSharedFile());
    }
  }

  @override
  void dispose() {
    HomeWidgetService.pendingSharedVaultBatchNotifier.removeListener(_onIncomingShare);
    if (sl.isRegistered<SyncManager>()) {
      sl<SyncManager>().dataRevision.removeListener(_onRevision);
    }
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _consumePendingSharedFile() async {
    final pending = HomeWidgetService.pendingSharedVaultBatchNotifier.value;
    if (pending == null || pending.seq == _lastSharedSeq || !mounted) return;
    _lastSharedSeq = pending.seq;
    HomeWidgetService.pendingSharedVaultBatchNotifier.value = null;

    final pickedFiles = <PickedVaultFile>[];
    for (final entry in pending.files) {
      final picked = await consumeSharedPlatformFile(
        path: entry.path,
        fileName: entry.fileName,
        mimeType: entry.mimeType,
      );
      if (picked != null) pickedFiles.add(picked);
    }
    if (!mounted) return;

    if (pickedFiles.isEmpty) {
      if (pending.skippedTooLarge > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              pending.skippedTooLarge == 1
                  ? 'Shared file exceeds the 25 MB Vault limit.'
                  : '${pending.skippedTooLarge} shared files exceed the 25 MB Vault limit.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    if (pickedFiles.length == 1) {
      await _promptAndSavePickedFile(
        pickedFiles.first,
        initialTitle: pending.title,
        skippedTooLarge: pending.skippedTooLarge,
      );
      return;
    }

    await _promptAndSavePickedBatch(
      pickedFiles,
      skippedTooLarge: pending.skippedTooLarge,
    );
  }

  VaultRepository? get _repo =>
      sl.isRegistered<VaultRepository>() ? sl<VaultRepository>() : null;

  Future<void> _handleUpload() async {
    final repo = _repo;
    if (repo == null || _busyUpload) return;

    setState(() => _busyUpload = true);
    try {
      final picked = await pickPlatformDocument();
      if (!mounted || picked == null) {
        if (mounted) setState(() => _busyUpload = false);
        return;
      }
      await _promptAndSavePickedFile(picked);
    } finally {
      if (mounted) setState(() => _busyUpload = false);
    }
  }

  Future<void> _promptAndSavePickedFile(
    PickedVaultFile picked, {
    String? initialTitle,
    int skippedTooLarge = 0,
  }) async {
    final repo = _repo;
    if (repo == null) return;
    if (mounted) setState(() => _busyUpload = true);
    try {
      if (picked.bytes.length > 25 * 1024 * 1024) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('File exceeds 25 MB limit per vault item.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return;
      }

      final defaultLabel = (initialTitle != null && initialTitle.trim().isNotEmpty)
          ? initialTitle.trim()
          : _stripExtension(picked.fileName);
      final titleCtrl = TextEditingController(text: defaultLabel);
      final notesCtrl = TextEditingController();
      var chosenCategory = picked.fileName.toLowerCase().contains('resume') ||
              picked.fileName.toLowerCase().contains('cv')
          ? 'Resume / CV'
          : 'General';
      var isPinned = chosenCategory == 'Resume / CV';

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDlg) => AlertDialog(
            title: const Text(
              'Save to Cross-Device Vault',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${picked.fileName} • ${_formatBytes(picked.bytes.length)}',
                    style: const TextStyle(fontSize: 11.5, color: Colors.grey),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Document Label',
                      hintText: 'e.g. Software Engineer Resume 2026',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: chosenCategory,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: VaultDocument.categories
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDlg(() => chosenCategory = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Optional Note / Tag',
                      hintText: 'e.g. Updated with Q4 projects',
                    ),
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: isPinned,
                    title: const Text('Pin to top of Vault', style: TextStyle(fontSize: 13)),
                    onChanged: (v) => setDlg(() => isPinned = v),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              ElevatedButton.icon(
                onPressed: () => Navigator.of(ctx).pop(true),
                icon: const Icon(Icons.cloud_upload_outlined, size: 16),
                label: const Text('Save & Sync'),
              ),
            ],
          ),
        ),
      );

      final titleText = titleCtrl.text.trim();
      final notesText = notesCtrl.text.trim();
      titleCtrl.dispose();
      notesCtrl.dispose();

      if (confirmed != true || !mounted) {
        return;
      }

      final result = await repo.saveNewDocument(
        title: titleText,
        fileName: picked.fileName,
        mimeType: picked.mimeType,
        bytes: picked.bytes,
        category: chosenCategory,
        isPinned: isPinned,
        notes: notesText,
      );

      if (mounted) {
        final baseMsg =
            result.cloudStatusNote ?? 'Saved "${result.doc.title}".';
        final suffix = skippedTooLarge > 0
            ? ' ($skippedTooLarge file(s) > 25 MB skipped)'
            : '';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$baseMsg$suffix'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busyUpload = false);
    }
  }

  Future<void> _promptAndSavePickedBatch(
    List<PickedVaultFile> pickedFiles, {
    int skippedTooLarge = 0,
  }) async {
    final repo = _repo;
    if (repo == null || pickedFiles.isEmpty) return;
    if (mounted) setState(() => _busyUpload = true);
    try {
      final totalBytes = pickedFiles.fold<int>(0, (sum, f) => sum + f.bytes.length);
      var chosenCategory = pickedFiles.any((f) =>
              f.fileName.toLowerCase().contains('resume') ||
              f.fileName.toLowerCase().contains('cv'))
          ? 'Resume / CV'
          : 'General';
      var isPinned = chosenCategory == 'Resume / CV';
      final notesCtrl = TextEditingController();

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDlg) => AlertDialog(
            title: Text(
              'Save ${pickedFiles.length} Files to Vault',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${pickedFiles.length} files • ${_formatBytes(totalBytes)}'
                    '${skippedTooLarge > 0 ? ' ($skippedTooLarge >25 MB skipped)' : ''}',
                    style: const TextStyle(fontSize: 11.5, color: Colors.grey),
                  ),
                  const SizedBox(height: 8),
                  for (final f in pickedFiles.take(4))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(
                        '• ${f.fileName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  if (pickedFiles.length > 4)
                    Text(
                      '+ ${pickedFiles.length - 4} more files',
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: chosenCategory,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: VaultDocument.categories
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDlg(() => chosenCategory = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Optional Batch Note',
                      hintText: 'Applied to all uploaded files',
                    ),
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: isPinned,
                    title: const Text('Pin uploaded files to top', style: TextStyle(fontSize: 13)),
                    onChanged: (v) => setDlg(() => isPinned = v),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              ElevatedButton.icon(
                onPressed: () => Navigator.of(ctx).pop(true),
                icon: const Icon(Icons.cloud_upload_outlined, size: 16),
                label: Text('Save All (${pickedFiles.length})'),
              ),
            ],
          ),
        ),
      );

      final notesText = notesCtrl.text.trim();
      notesCtrl.dispose();
      if (confirmed != true || !mounted) return;

      for (final f in pickedFiles) {
        await repo.saveNewDocument(
          title: _stripExtension(f.fileName),
          fileName: f.fileName,
          mimeType: f.mimeType,
          bytes: f.bytes,
          category: chosenCategory,
          isPinned: isPinned,
          notes: notesText,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Saved ${pickedFiles.length} files to your Cross-Device Vault'
              '${skippedTooLarge > 0 ? ' ($skippedTooLarge >25 MB skipped)' : ''}.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busyUpload = false);
    }
  }

  Future<void> _openDoc(VaultDocument doc, {bool forceDownload = false}) async {
    final repo = _repo;
    if (repo == null) return;
    setState(() => _loadingDocId = doc.id);
    try {
      final bytes = await repo.fetchDocumentBytes(doc);
      if (!mounted) return;
      if (bytes == null || bytes.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Document unavailable offline. Sign in & sync cloud storage first.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }

      final ok = await openOrDownloadPlatformDocument(
        bytes: bytes,
        fileName: doc.fileName,
        mimeType: doc.mimeType,
        forceDownload: forceDownload,
      );
      if (mounted && forceDownload && ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Saved "${doc.fileName}" cleanly.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingDocId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final isAuthed =
        sl.isRegistered<SupabaseService>() && sl<SupabaseService>().isAuthenticated;
    final repo = _repo;
    final docs = repo?.getDocuments() ?? const <VaultDocument>[];

    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = docs.where((d) {
      if (_selectedCategory != 'All' && d.category != _selectedCategory) {
        return false;
      }
      if (q.isNotEmpty) {
        final hay = '${d.title} ${d.fileName} ${d.category} ${d.notes ?? ''}'.toLowerCase();
        return hay.contains(q);
      }
      return true;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Security + Upload Hero
        CalmCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: primaryColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(Icons.folder_shared_outlined, size: 19, color: primaryColor),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAuthed ? 'PRIVATE CLOUD FILE VAULT (LOCKED TO YOU)' : 'LOCAL FILE VAULT (SIGN IN TO SYNC)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.9,
                            color: isAuthed ? primaryColor : Colors.amber,
                          ),
                        ),
                        const Text(
                          'Store resumes, PDFs, IDs & docs on Laptop and access them on Phone.',
                          style: TextStyle(fontSize: 11.5, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: _busyUpload ? null : _handleUpload,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,
                    ),
                    icon: _busyUpload
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.upload_file_rounded, size: 16),
                    label: Text(
                      _busyUpload ? 'Uploading...' : 'Upload PDF / Doc / File',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  if (sl.isRegistered<SyncManager>())
                    OutlinedButton.icon(
                      onPressed: () async {
                        final ok = await sl<SyncManager>().synchronize();
                        if (context.mounted) {
                          setState(() {});
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                ok
                                    ? 'Synced Cloud File Vault (${sl<SyncManager>().lastSummary?.describe() ?? 'OK'}).'
                                    : 'Sign in inside Settings to sync across devices.',
                              ),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.sync_rounded, size: 16),
                      label: const Text('Sync Now', style: TextStyle(fontSize: 12)),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Search
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Search resumes, PDFs, notes...',
            prefixIcon: const Icon(Icons.search, size: 19),
            suffixIcon: _searchCtrl.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear, size: 18),
                    onPressed: () => setState(() => _searchCtrl.clear()),
                  )
                : null,
          ),
        ),
        const SizedBox(height: 10),

        // Categories
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: ['All', ...VaultDocument.categories].map((cat) {
              final sel = _selectedCategory == cat;
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(cat, style: const TextStyle(fontSize: 11.5)),
                  selected: sel,
                  onSelected: (_) => setState(() => _selectedCategory = cat),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),

        if (filtered.isEmpty)
          CalmCard(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: Column(
                children: [
                  Icon(Icons.description_outlined, size: 42, color: Colors.grey.withValues(alpha: 0.5)),
                  const SizedBox(height: 10),
                  const Text(
                    'No Documents in Vault Yet',
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Upload your Resume, PDF, DOCX, ID scan, or reference doc to use across Laptop & Phone.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
          )
        else
          ...filtered.map((doc) {
            final loading = _loadingDocId == doc.id;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: CalmCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: (doc.isPdf ? Colors.redAccent : primaryColor)
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            doc.extensionLabel.length > 4
                                ? doc.extensionLabel.substring(0, 4)
                                : doc.extensionLabel,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              color: doc.isPdf ? Colors.redAccent : primaryColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  if (doc.isPinned) ...[
                                    Icon(Icons.push_pin_rounded, size: 13, color: primaryColor),
                                    const SizedBox(width: 4),
                                  ],
                                  Expanded(
                                    child: Text(
                                      doc.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${doc.fileName} • ${doc.formattedSize} • ${doc.category} • ${DateFormat('MMM d').format(doc.updatedAt)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11, color: Colors.grey),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuButton<String>(
                          icon: const Icon(Icons.more_vert, size: 18),
                          onSelected: (val) async {
                            if (val == 'pin') {
                              await repo?.updateDocument(
                                doc.copyWith(isPinned: !doc.isPinned),
                              );
                              if (mounted) setState(() {});
                            } else if (val == 'download') {
                              await _openDoc(doc, forceDownload: true);
                            } else if (val == 'delete') {
                              await repo?.deleteDocument(doc);
                              if (mounted) setState(() {});
                            }
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: 'pin',
                              child: Text(doc.isPinned ? 'Unpin' : 'Pin to Top'),
                            ),
                            const PopupMenuItem(
                              value: 'download',
                              child: Text('Save / Download File'),
                            ),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Text('Delete from Vault', style: TextStyle(color: Colors.redAccent)),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (doc.notes != null && doc.notes!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        doc.notes!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5, color: Colors.grey),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        ElevatedButton.icon(
                          onPressed: loading ? null : () => _openDoc(doc),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryColor,
                            foregroundColor: Colors.white,
                            minimumSize: Size.zero,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                          ),
                          icon: loading
                              ? const SizedBox(
                                  width: 13,
                                  height: 13,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.open_in_new_rounded, size: 14),
                          label: Text(
                            loading ? 'Loading...' : 'Open / View',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: loading
                              ? null
                              : () => _openDoc(doc, forceDownload: true),
                          style: OutlinedButton.styleFrom(
                            minimumSize: Size.zero,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          ),
                          icon: const Icon(Icons.download_rounded, size: 14),
                          label: const Text('Download', style: TextStyle(fontSize: 11.5)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  String _stripExtension(String name) {
    final idx = name.lastIndexOf('.');
    return idx > 0 ? name.substring(0, idx) : name;
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}
