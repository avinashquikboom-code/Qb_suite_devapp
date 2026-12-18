import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../data/repositories/dev_repository.dart';

class DevAttachmentsSection extends StatefulWidget {
  final DevRepository repository;
  final List<Map<String, dynamic>> attachments;
  final bool editable;
  final ValueChanged<List<Map<String, dynamic>>>? onChanged;
  final Future<void> Function(List<Map<String, dynamic>> added)? onAttachImmediate;

  const DevAttachmentsSection({
    super.key,
    required this.repository,
    required this.attachments,
    this.editable = true,
    this.onChanged,
    this.onAttachImmediate,
  });

  @override
  State<DevAttachmentsSection> createState() => _DevAttachmentsSectionState();
}

class _DevAttachmentsSectionState extends State<DevAttachmentsSection> {
  final Map<String, String> _signedUrls = {};
  bool _uploading = false;
  double _progress = 0;
  String? _errorText;
  PlatformFile? _failedFile;

  @override
  void initState() {
    super.initState();
    _resolveUrls();
  }

  @override
  void didUpdateWidget(covariant DevAttachmentsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.attachments != widget.attachments) {
      _resolveUrls();
    }
  }

  Future<void> _resolveUrls() async {
    for (final att in widget.attachments) {
      final key = (att['key'] ?? att['url'] ?? '').toString();
      if (key.isEmpty || _signedUrls.containsKey(key)) continue;
      if (key.startsWith('http://') || key.startsWith('https://')) {
        if (mounted) setState(() => _signedUrls[key] = key);
        continue;
      }
      try {
        final signed = await widget.repository.getSignedAttachmentUrl(key);
        if (signed.isNotEmpty && mounted) {
          setState(() => _signedUrls[key] = signed);
        }
      } catch (_) {}
    }
  }

  bool _isImage(Map<String, dynamic> att) {
    final name = (att['fileName'] ?? att['name'] ?? att['key'] ?? att['url'] ?? '')
        .toString()
        .toLowerCase();
    final mime = (att['mimeType'] ?? '').toString().toLowerCase();
    return mime.startsWith('image/') ||
        name.endsWith('.png') ||
        name.endsWith('.jpg') ||
        name.endsWith('.jpeg') ||
        name.endsWith('.webp');
  }

  Future<void> _pickAndUpload() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['png', 'jpg', 'jpeg', 'webp', 'pdf'],
    );
    if (files.isEmpty) return;
    for (final f in files) {
      await _uploadFile(f);
    }
  }

  Future<void> _uploadFile(PlatformFile file) async {
    final path = file.path;
    if (path == null || path.isEmpty) return;
    setState(() {
      _uploading = true;
      _progress = 0;
      _errorText = null;
      _failedFile = null;
    });
    try {
      final uploaded = await widget.repository.uploadDevAttachment(
        path,
        fileName: file.name,
        onSendProgress: (sent, total) {
          if (total > 0 && mounted) {
            setState(() => _progress = sent / total);
          }
        },
      );
      final item = <String, dynamic>{
        'key': uploaded['key'] ?? uploaded['url'],
        'url': uploaded['url'] ?? uploaded['key'],
        'fileName': uploaded['fileName'] ?? file.name,
        if (uploaded['mimeType'] != null) 'mimeType': uploaded['mimeType'],
        if (uploaded['fileSize'] != null) 'fileSize': uploaded['fileSize'],
      };
      if (widget.onAttachImmediate != null) {
        await widget.onAttachImmediate!([item]);
      } else if (widget.onChanged != null) {
        widget.onChanged!([...widget.attachments, item]);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorText = 'Upload failed: ${file.name}';
          _failedFile = file;
        });
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  void _openFullScreen(String url, String title) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          children: [
            InteractiveViewer(
              child: Center(
                child: Image.network(url, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            Positioned(
              bottom: 12,
              left: 16,
              right: 16,
              child: Text(
                title,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Attachments (${widget.attachments.length})',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            if (widget.editable)
              TextButton.icon(
                onPressed: _uploading ? null : _pickAndUpload,
                icon: const Icon(Icons.attach_file, size: 18),
                label: Text(_uploading ? 'Uploading...' : 'Attach'),
              ),
          ],
        ),
        if (_uploading) LinearProgressIndicator(value: _progress > 0 ? _progress : null),
        if (_errorText != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _errorText!,
                    style: const TextStyle(color: Colors.red, fontSize: 12),
                  ),
                ),
                if (_failedFile != null)
                  TextButton(
                    onPressed: () => _uploadFile(_failedFile!),
                    child: const Text('Retry'),
                  ),
              ],
            ),
          ),
        if (widget.attachments.isNotEmpty)
          SizedBox(
            height: 88,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: widget.attachments.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final att = widget.attachments[idx];
                final key = (att['key'] ?? att['url'] ?? '').toString();
                final url = _signedUrls[key];
                final name = (att['fileName'] ?? att['name'] ?? 'File').toString();
                final isImg = _isImage(att);

                return Stack(
                  children: [
                    GestureDetector(
                      onTap: isImg && url != null ? () => _openFullScreen(url, name) : null,
                      child: Container(
                        width: 88,
                        height: 88,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.grey.shade300),
                          color: Colors.grey.shade100,
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: isImg && url != null
                            ? Image.network(url, fit: BoxFit.cover)
                            : Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    isImg ? Icons.image_outlined : Icons.insert_drive_file_outlined,
                                    color: Colors.grey.shade600,
                                  ),
                                  const SizedBox(height: 4),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 4),
                                    child: Text(
                                      name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 10),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                    if (widget.editable && widget.onChanged != null)
                      Positioned(
                        top: 2,
                        right: 2,
                        child: InkWell(
                          onTap: () {
                            final next = [...widget.attachments]..removeAt(idx);
                            widget.onChanged!(next);
                          },
                          child: Container(
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            padding: const EdgeInsets.all(3),
                            child: const Icon(Icons.close, size: 12, color: Colors.white),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }
}
