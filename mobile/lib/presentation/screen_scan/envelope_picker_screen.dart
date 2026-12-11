import 'package:asc_common/asc_common.dart';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../controller/envelope_scan_controller.dart';
import '../../utils/analytics.dart';
import '../../utils/toast_utils.dart';
import '../../values/app_colors.dart';
import '../../values/route_name.dart';
import '../common_components/components.dart';
import 'scan_camera_screen.dart';

/// Màn "Chọn ảnh phong bì": lưới ảnh trong máy (Tất cả ảnh / Album), chọn 1 ảnh -> AI đọc tên.
class EnvelopePickerScreen extends StatefulWidget {
  const EnvelopePickerScreen({super.key});

  @override
  State<EnvelopePickerScreen> createState() => _EnvelopePickerScreenState();
}

class _EnvelopePickerScreenState extends State<EnvelopePickerScreen> {
  final EnvelopeScanController _scan = Get.find<EnvelopeScanController>();
  final ScrollController _scroll = ScrollController();

  bool _loading = true;
  bool _denied = false;
  bool _albumsTab = false;
  List<AssetPathEntity> _albums = const [];
  AssetPathEntity? _current;
  final List<AssetEntity> _assets = [];
  int _page = 0;
  bool _more = true;
  bool _loadingMore = false;
  AssetEntity? _picked;
  bool _using = false;

  static const _pageSize = 60;

  @override
  void initState() {
    super.initState();
    Analytics.scanStart('gallery');
    _scan.reset();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 600) _loadMore();
    });
    _init();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final ps = await PhotoManager.requestPermissionExtend();
    if (!ps.hasAccess) {
      if (mounted) setState(() {
        _denied = true;
        _loading = false;
      });
      return;
    }
    try {
      _albums = await PhotoManager.getAssetPathList(type: RequestType.image);
      _current = _albums.isEmpty ? null : _albums.first;
      await _loadAssets(reset: true);
    } catch (_) {
      Toast.show('scan_gallery_failed'.tr);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadAssets({bool reset = false}) async {
    final cur = _current;
    if (cur == null) return;
    if (reset) {
      _assets.clear();
      _page = 0;
      _more = true;
    }
    final list = await cur.getAssetListPaged(page: _page, size: _pageSize);
    _assets.addAll(list);
    _more = list.length == _pageSize;
    _page++;
    if (mounted) setState(() {});
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_more || _current == null) return;
    _loadingMore = true;
    try {
      await _loadAssets();
    } finally {
      _loadingMore = false;
    }
  }

  Future<void> _use() async {
    final a = _picked;
    if (a == null || _using) return;
    Analytics.buttonTap('scan', 'use_photo');
    setState(() => _using = true);
    try {
      final Uint8List? bytes = await a.thumbnailDataWithSize(const ThumbnailSize(1600, 1600), quality: 90);
      if (bytes == null) {
        Toast.show('scan_gallery_failed'.tr);
        return;
      }
      final running = _scan.useImage(bytes);
      // Hiện thẻ tiến trình trong lúc AI đọc.
      await running;
      if (!mounted) return;
      await Get.toNamed<void>(RouteName.scanConfirm);
      _scan.reset();
    } finally {
      if (mounted) setState(() => _using = false);
    }
  }

  @override
  Widget build(BuildContext context) => GradientScaffold(
    body: SafeArea(
      child: Stack(
        children: [
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 12, 0),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'back'.tr,
                      icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                      onPressed: () {
                        Analytics.buttonTap('scan', 'picker_back');
                        Get.back();
                      },
                    ),
                    Expanded(
                      child: Text(
                        'scan_pick_title'.tr,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
              ),
              _tabs(),
              Expanded(child: _body()),
              _bottomBar(),
            ],
          ),
          if (_using)
            Positioned(
              left: 16,
              right: 16,
              bottom: 90,
              child: Obx(() => ScanProgressCard(phase: _scan.phase.value, progress: _scan.progress)),
            ),
        ],
      ),
    ),
  );

  Widget _tabs() {
    Widget t(String label, IconData i, bool on, VoidCallback onTap) => Expanded(
      child: AppTouchable(borderRadius: BorderRadius.circular(14), 
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: on ? AppColors.chip : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(i, color: on ? AppColors.primary : AppColors.textSecondary, size: 20),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: on ? AppColors.primary : AppColors.textSecondary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          t('scan_tab_all'.tr, Icons.image_outlined, !_albumsTab, () {
            if (_albumsTab) Analytics.buttonTap('scan', 'tab_all');
            setState(() => _albumsTab = false);
          }),
          t('scan_tab_album'.tr, Icons.folder_outlined, _albumsTab, () {
            if (!_albumsTab) Analytics.buttonTap('scan', 'tab_album');
            setState(() => _albumsTab = true);
          }),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_denied) {
      return EmptyState(
        icon: Icons.photo_library_outlined,
        title: 'scan_gallery_denied'.tr,
        actionLabel: 'open_settings'.tr,
        onAction: PhotoManager.openSetting,
      );
    }
    if (_albumsTab) return _albumList();
    if (_assets.isEmpty) {
      return EmptyState(icon: Icons.photo_outlined, title: 'scan_gallery_empty'.tr);
    }
    return GridView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemCount: _assets.length,
      itemBuilder: (_, i) => _Thumb(
        asset: _assets[i],
        selected: _picked?.id == _assets[i].id,
        onTap: () => setState(() => _picked = _picked?.id == _assets[i].id ? null : _assets[i]),
      ),
    );
  }

  Widget _albumList() => ListView(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
    children: [
      for (final a in _albums)
        FutureBuilder<int>(
          future: a.assetCountAsync,
          builder: (ctx, snap) => ListTile(
            leading: Icon(Icons.folder_outlined, color: AppColors.primary),
            title: Text(a.name, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${snap.data ?? 0}'),
            trailing: _current?.id == a.id ? Icon(Icons.check_rounded, color: AppColors.primary) : null,
            onTap: () async {
              Analytics.buttonTap('scan', 'pick_album');
              setState(() {
                _current = a;
                _albumsTab = false;
                _loading = true;
              });
              await _loadAssets(reset: true);
              if (mounted) setState(() => _loading = false);
            },
          ),
        ),
    ],
  );

  Widget _bottomBar() => Container(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
    decoration: BoxDecoration(
      color: AppColors.surface,
      border: Border(top: BorderSide(color: AppColors.border)),
    ),
    child: Row(
      children: [
        if (_picked != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(width: 52, height: 52, child: _Thumb(asset: _picked!, selected: false, onTap: null)),
          )
        else
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: AppColors.chip, borderRadius: BorderRadius.circular(10)),
            child: Icon(Icons.image_outlined, color: AppColors.primary),
          ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            _picked == null ? 'scan_none_picked'.tr : 'scan_picked_one'.tr,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        SizedBox(
          width: 170,
          child: PrimaryButton(
            label: 'scan_use_photo'.tr,
            icon: Icons.check_rounded,
            loading: _using,
            onPressed: _picked == null ? null : _use,
          ),
        ),
      ],
    ),
  );
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.asset, required this.selected, required this.onTap});
  final AssetEntity asset;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => AppTouchable(borderRadius: BorderRadius.circular(14), 
    onTap: onTap,
    child: Stack(
      fit: StackFit.expand,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: FutureBuilder<Uint8List?>(
            future: asset.thumbnailDataWithSize(const ThumbnailSize(300, 300)),
            builder: (ctx, snap) => snap.data == null
                ? Container(color: AppColors.chip)
                : Image.memory(snap.data!, fit: BoxFit.cover, gaplessPlayback: true),
          ),
        ),
        if (selected)
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.primary, width: 3),
            ),
          ),
        if (onTap != null)
          Positioned(
            top: 8,
            right: 8,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: selected ? AppColors.primary : Colors.transparent,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: selected ? const Icon(Icons.check_rounded, color: Colors.white, size: 16) : null,
            ),
          ),
      ],
    ),
  );
}
