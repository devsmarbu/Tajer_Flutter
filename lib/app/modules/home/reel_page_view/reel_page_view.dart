import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:get/get.dart';
import 'package:tajer/app/modules/home/reel_page_view/reel_page_controller.dart';
import 'package:tajer/app/modules/product_detail/shop_detail_view/shop_detail_view.dart';
import 'package:tajer/common/widgets/bogo_badge.dart';
import 'package:video_player/video_player.dart';
import '../../../core/routes/app_routes.dart';
import '../../product_detail/select_size/select_size_controller.dart';
import '../../product_detail/select_size/select_size_view.dart';
import '../../product_detail/share_activity/share_activity_view.dart';
import '../home_model.dart';

// ---------------- REEL PAGE ----------------
class ReelPage extends StatefulWidget {
  final List<HomeProduct> products;

  const ReelPage({super.key, required this.products});

  @override
  State<ReelPage> createState() => _ReelPageState();
}

class _ReelPageState extends State<ReelPage> {
  final PageController _pageController = PageController();
  final Map<String, VideoPlayerController> _playerCache = {};
  final Map<String, Future<void>> _initializationFutures = {};

  final _controller = Get.put(ReelPageController());

  int currentIndex = 0;
  bool isMuted = false;
  int _activeIndexToken = 0;
  @override
  void initState() {
    super.initState();

    // 1️⃣ Show the tapped product immediately
    _controller.setInitialProducts(widget.products);

    // 2️⃣ Play it instantly
    if (_controller.products.isNotEmpty) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _playInitialVideo();
          _preloadNext();
        }
      });
    }

    // 3️⃣ Fetch more products AFTER first frame is rendered
    Future.delayed(const Duration(milliseconds: 400), () {
      if (mounted) _controller.loadProducts();
    });
  }

  void _playInitialVideo() {
    final url = _controller.products[0].productVideoUrl ?? "";
    final controller = _getController(url);

    // Add listener to wait for initialization before playing
    void listener() {
      if (controller.value.isInitialized) {
        controller.setLooping(true);
        controller.setVolume(isMuted ? 0 : 1);
        controller.seekTo(const Duration());
        controller.play();
        controller.removeListener(listener);
        if (mounted) setState(() {});
      }
    }

    controller.addListener(listener);
  }

  void _preloadNext() {
    final nextIndex = currentIndex + 1;
    if (nextIndex < _controller.products.length) {
      final nextUrl = _controller.products[nextIndex].productVideoUrl ?? "";
      _getController(nextUrl, notifyOnInit: false);
    }
  }

  Future<void> _initializeController(
    VideoPlayerController controller,
    String url,
    bool notifyOnInit,
  ) async {
    if (_initializationFutures.containsKey(url)) {
      return _initializationFutures[url];
    }

    final completer = Completer<void>();
    _initializationFutures[url] = completer.future;

    controller
        .initialize()
        .then((_) {
          controller
            ..setLooping(true)
            ..setVolume(isMuted ? 0 : 1);
          if (notifyOnInit && mounted) setState(() {});
          completer.complete();
        })
        .catchError((error) {
          debugPrint("⚠️ Error initializing video for $url: $error");
          if (!completer.isCompleted) completer.completeError(error);
        })
        .whenComplete(() {
          _initializationFutures.remove(url);
        });

    return completer.future;
  }

  VideoPlayerController _getController(String url, {bool notifyOnInit = true}) {
    if (_playerCache.containsKey(url)) {
      // Cache hit: Reuse existing controller (already initialized or initializing)
      // This ensures instant playback for repeated URLs without reinitialization
      final controller = _playerCache[url]!;
      if (!controller.value.isInitialized &&
          !_initializationFutures.containsKey(url)) {
        _initializeController(controller, url, notifyOnInit);
      }
      return controller;
    } else {
      // Cache miss: Create new controller and initialize
      final controller = VideoPlayerController.networkUrl(Uri.parse(url));
      _playerCache[url] = controller;
      _initializeController(controller, url, notifyOnInit);
      return controller;
    }
  }

  void _pauseAndResetOthers(String currentUrl) {
    _playerCache.forEach((url, controller) {
      if (url != currentUrl) {
        if (controller.value.isInitialized) {
          controller.pause();
          controller.seekTo(const Duration());
        }
      }
    });
  }

  Future<void> _playCurrentVideo(String url, int token) async {
    final controller = _getController(url);

    if (_initializationFutures.containsKey(url)) {
      await _initializationFutures[url];
    }

    // ❌ Initialization finished late — ignore
    if (token != _activeIndexToken) {
      controller.setVolume(0);
      return;
    }

    if (!controller.value.isInitialized) return;

    await controller.seekTo(Duration.zero);
    controller
      ..setLooping(true)
      ..setVolume(isMuted ? 0 : 1)
      ..play();
  }

  @override
  void dispose() {
    for (final controller in _playerCache.values) {
      controller.dispose();
    }
    _playerCache.clear();
    _pageController.dispose();
    super.dispose();
  }

  void _pauseAll() {
    for (final controller in _playerCache.values) {
      if (controller.value.isInitialized && controller.value.isPlaying) {
        controller.pause();
        controller.setVolume(0);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Obx(() {
        final products = _controller.products;

        if (products.isEmpty) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.white),
          );
        }

        return PageView.builder(
          // key: ValueKey(products.length),
          // 👈 rebuilds safely when count changes
          scrollDirection: Axis.vertical,
          controller: _pageController,
          itemCount: products.length,
          onPageChanged: (index) async {
            setState(() => currentIndex = index);
            _activeIndexToken++; // 🔥 invalidate old inits
            _controller.onPageChanged(index);
            final currentUrl = products[index].productVideoUrl ?? "";
            _pauseAll(); // ✅ HARD STOP ALL AUDIO

            // Pause and reset others
            // _pauseAndResetOthers(currentUrl);
            // Play current one
            unawaited(_playCurrentVideo(currentUrl, _activeIndexToken));

            // Preload next video early
            _preloadNext();

            debugPrint("page changing :- $index");
            debugPrint("product length :- ${products.length}");
            debugPrint("hasMore value :- ${_controller.hasMore.value}");
            // debugPrint("isLoading value :- ${_controller.isLoading.value}");
            // ✅ Safe auto-load trigger
            if (_controller.hasMore.value && index >= products.length - 1) {
              debugPrint("📥 Auto-loading more reels...");
              unawaited(_controller.loadMoreProducts());
            }
          },
          itemBuilder: (context, index) {
            final product = products[index];
            final controller = _getController(product.productVideoUrl ?? "");

            return ReelCell(
              product: product,
              controller: controller,
              isMuted: isMuted,
              onMuteChanged: (muted) {
                setState(() => isMuted = muted);
                for (final c in _playerCache.values) {
                  if (c.value.isInitialized) {
                    c.setVolume(muted ? 0 : 1);
                  }
                }
              },
            );
          },
        );
      }),
    );
  }
}

// ---------------- REEL CELL ----------------

class ReelCell extends StatefulWidget {
  final HomeProduct product;
  final VideoPlayerController controller;
  final bool isMuted;
  final Function(bool) onMuteChanged;

  const ReelCell({
    super.key,
    required this.product,
    required this.controller,
    required this.isMuted,
    required this.onMuteChanged,
  });

  @override
  State<ReelCell> createState() => _ReelCellState();
}

class _ReelCellState extends State<ReelCell> {
  bool _showVolumeIcon = false;
  late bool _isMuted;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    _isMuted = widget.isMuted;
  }

  void _toggleVolume() {
    setState(() {
      _isMuted = !_isMuted;
      _showVolumeIcon = true;
    });

    // Apply volume change
    widget.controller.setVolume(_isMuted ? 0 : 1);
    widget.onMuteChanged(_isMuted);

    // Reset hide timer
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _showVolumeIcon = false);
    });
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final _controller = Get.put(ReelPageController());

    return GestureDetector(
      onTap: _toggleVolume, // 👈 tap anywhere on video
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 🎥 Background video
          ValueListenableBuilder(
            valueListenable: widget.controller,
            builder: (context, VideoPlayerValue value, child) {
              // final showLoader = !value.isInitialized || value.isBuffering;

              return Stack(
                fit: StackFit.expand,
                children: [
                  if (value.isInitialized)
                    AnimatedOpacity(
                      opacity: /*showLoader ? 0.0 :*/ 1.0,
                      duration: const Duration(milliseconds: 250),
                      child: FittedBox(
                        fit: BoxFit.cover, // or BoxFit.contain for full video
                        child: SizedBox(
                          width: widget.controller.value.size.width,
                          height: widget.controller.value.size.height,
                          child: AspectRatio(
                            aspectRatio: widget.controller.value.aspectRatio,
                            child: VideoPlayer(widget.controller),
                          ),
                        ),
                      ),
                    ),
                  // if (showLoader)
                  //   const Center(
                  //     child: CircularProgressIndicator(color: Colors.white),
                  //   ),
                ],
              );
            },
          ),

          // 🧭 Top bar (Back + Title)
          Positioned(
            top: MediaQuery.of(context).padding.top + 10,
            left: 10,
            right: 10,
            child: Row(
              children: [
                _glassButton(
                  icon: Icons.arrow_back,
                  onTap: () => Navigator.pop(context),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Center(
                    child: InkWell(
                      onTap: () async {
                        if (widget.controller.value.isInitialized) {
                          await widget.controller.pause();
                        }
                        await AppRoutes.goToProductListPage(
                          brandId: product.brandId ?? '',
                          prodCatId: '',
                          productVideoAvailable: '0',
                          titleHeader: product.brandName ?? '',
                        );
                        // ▶️ Resume when coming back (optional)
                        if (mounted && widget.controller.value.isInitialized) {
                          widget.controller.play();
                        }
                      },
                      child: Text(
                        product.brandName ?? "",
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          fontFamily: 'Nunito',
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 40),
              ],
            ),
          ),

          // 🔇 Centered fade-in/fade-out volume icon
          if (_showVolumeIcon)
            Center(
              child: AnimatedOpacity(
                opacity: _showVolumeIcon ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 300),
                child: Container(
                  width: 70,
                  height: 70,
                  decoration: const BoxDecoration(
                    color: Colors.black38,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _isMuted ? Icons.volume_off : Icons.volume_up,
                    color: Colors.white,
                    size: 32,
                  ),
                ),
              ),
            ),

          // 🏪 Shop logo + name (above product card)
          Positioned(
            left: 16,
            bottom: 190,
            child: GestureDetector(
              onTap: () async {
                if (widget.controller.value.isInitialized) {
                  await widget.controller.pause();
                }
                await _controller.goToShopDetailView(
                  product.shopId ?? "",
                  product.selprod_user_id ?? "",
                );
                // ▶️ Resume when coming back (optional)
                if (mounted && widget.controller.value.isInitialized) {
                  widget.controller.play();
                }
              },
              child: Row(
                children: [
                  Container(
                    height: 60,
                    width: 60,
                    clipBehavior: Clip.hardEdge,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Image.network(
                      product.shopLogoUrl ?? "",
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    product.shopName ?? "",
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      fontFamily: 'Nunito',
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 🧾 Product info card (bottom)
          Positioned(
            left: 12,
            right: 12,
            bottom: 20,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  // Product text info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GestureDetector(
                          onTap: () async {
                            if (widget.controller.value.isInitialized) {
                              await widget.controller.pause();
                            }

                            // ➡️ Navigate
                            await Get.toNamed(
                              AppRoutes.productDetail,
                              arguments: {
                                "productId": product.selprodId,
                                "titleHeader": product.selprodTitle,
                              },
                            );

                            // ▶️ Resume when coming back (optional)
                            if (mounted &&
                                widget.controller.value.isInitialized) {
                              widget.controller.play();
                            }
                          },
                          child: Text(
                            product.productName ?? "",
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'Nunito',
                              decoration:
                                  TextDecoration.underline, // optional styling
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              product.theprice ?? "",
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (product.specialPriceFound == "1")
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    product.selprodPrice ?? "",
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.7),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      decoration: TextDecoration.lineThrough,
                                      decorationColor: Colors.white.withOpacity(0.7),
                                    ),
                                  ),
                                  if ((product.discount ?? "").isNotEmpty) ...
                                  [
                                    const SizedBox(width: 6),
                                    Text(
                                      product.discount ?? "",
                                      style: const TextStyle(
                                        color: Colors.greenAccent,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            if (resolveBogoLabel(
                              bogoLabel: product.bogoLabel,
                              bogoFound: product.bogoFound,
                              bogoBuyQty: product.bogoBuyQty,
                              bogoFreeQty: product.bogoFreeQty,
                                  bogoRibbon: product.bogoRibbon,
                            ).isNotEmpty) ...[
                              const SizedBox(height: 4),
                              BogoBadge(
                                label: resolveBogoLabel(
                                  bogoLabel: product.bogoLabel,
                                  bogoFound: product.bogoFound,
                                  bogoBuyQty: product.bogoBuyQty,
                                  bogoFreeQty: product.bogoFreeQty,
                                  bogoRibbon: product.bogoRibbon,
                                ),
                                ribbon: product.bogoRibbon,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          product.brandName ?? "",
                          style: TextStyle(
                            color: Colors.grey.shade400,
                            fontSize: 12,
                            fontWeight: FontWeight.w400,
                            fontFamily: 'Nunito',
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Product image + add button
                  Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.bottomRight,
                    children: [
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () async {
                            if (widget.controller.value.isInitialized) {
                              await widget.controller.pause();
                            }
                            await Get.toNamed(
                              AppRoutes.productDetail,
                              arguments: {
                                "productId": product.selprodId,
                                "titleHeader": product.selprodTitle,
                              },
                            );
                            if (mounted &&
                                widget.controller.value.isInitialized) {
                              widget.controller.play();
                            }
                          },
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.network(
                              product.productImageUrl ?? "",
                              width: 100,
                              height: 100,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: -5,
                        right: -5,
                        child: GestureDetector(
                          onTap: () {
                            // final productId = product.selprodId ?? "";
                            // final sizeController = Get.put(
                            //   SelectSizeController(productId),
                            // );
                            // sizeController.addToCart(productId);
                            final options = product.productOptions;
                            if (options != null && options.isNotEmpty) {
                              final firstOptionValues =
                                  options.first.values ?? [];
                              if (firstOptionValues.isNotEmpty) {
                                showModalBottomSheet(
                                  context: context,
                                  isScrollControlled: true,
                                  backgroundColor: Colors.transparent,
                                  builder: (context) => SelectSizeView(
                                    price: product.selprodPrice ?? "",
                                    productId: firstOptionValues.first.selprodId ?? "",
                                    productOptions: options,
                                    currencyCode:
                                        product.selprodPrice?.replaceAll(
                                          RegExp(r'[0-9.]'),
                                          '',
                                        ) ??
                                        "\$",
                                    productName: product.productName ?? '', isSizeChartAvailable: '',
                                  ),
                                );
                              } else {
                                final sizeController = Get.put(
                                  SelectSizeController(product.selprodId ?? ''),
                                );
                                sizeController.addToCart(
                                  product.selprodId ?? '',
                                  product.productName ?? '',
                                  product.selprodPrice ?? '',
                                  directAddedToCart: '1'
                                );
                              }
                            } else {
                              final sizeController = Get.put(
                                SelectSizeController(product.selprodId ?? ''),
                              );
                              sizeController.addToCart(
                                product.selprodId ?? '',
                                product.productName ?? '',
                                product.selprodPrice ?? '',
                                directAddedToCart: '1'
                              );
                            }
                          },
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.12),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: const Center(
                              child: Icon(
                                Icons.shopping_bag_outlined,
                                color: Colors.black,
                                size: 25,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // 📤 Share button (bottom-right)
          Positioned(
            right: 16,
            bottom: 180,
            child: GestureDetector(
              onTap: () {
                debugPrint("Share: ${product.productDetailUrl}");
                ShareProductUtil.shareProduct(
                  context: context,
                  productUrl: product.productDetailUrl ?? "",
                  productTitle: product.selprodTitle ?? "",
                  // assetImagePath: "assets/images/app_logo.png",
                );
              },
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.black45,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Image.asset(
                      "assets/images/shareIcon.png",
                      height: 22,
                      width: 22,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    "Share",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontFamily: 'Nunito',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 🔹 Glass-style back button
  Widget _glassButton({required IconData icon, VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.black45,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }
}
