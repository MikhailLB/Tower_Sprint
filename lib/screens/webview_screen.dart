import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../app_assets.dart';

/// Generic in-app browser used for Privacy Policy and Support pages.
class WebViewScreen extends StatefulWidget {
  const WebViewScreen({super.key, required this.title, required this.url});

  final String title;
  final String url;

  @override
  State<WebViewScreen> createState() => _WebViewScreenState();
}

class _WebViewScreenState extends State<WebViewScreen> {
  late final WebViewController _controller;
  bool _loading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF0B2740))
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) {
              setState(() {
                _loading = true;
                _hasError = false;
              });
            }
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
          onWebResourceError: (WebResourceError error) {
            // Only surface hard navigation failures (not sub-resource hiccups).
            if (error.isForMainFrame ?? true) {
              if (mounted) {
                setState(() {
                  _hasError = true;
                  _loading = false;
                });
              }
            }
          },
        ),
      );
    _load();
  }

  void _load() {
    setState(() {
      _hasError = false;
      _loading = true;
    });
    _controller.loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: const Color(0xFF1E88E5),
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: <Widget>[
          if (!_hasError) WebViewWidget(controller: _controller),
          if (_loading && !_hasError)
            const Center(
              child: CircularProgressIndicator(color: Color(0xFFFF7A18)),
            ),
          if (_hasError) _ErrorView(onRetry: _load),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final bool isPortrait =
        MediaQuery.orientationOf(context) == Orientation.portrait;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Image.asset(
          isPortrait ? AppAssets.verticalNoWifi : AppAssets.horizontalNoWifi,
          fit: BoxFit.cover,
        ),
        Align(
          alignment: const Alignment(0, 0.8),
          child: ElevatedButton.icon(
            onPressed: onRetry,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF7A18),
              foregroundColor: Colors.white,
              padding:
                  const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
              textStyle: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ),
      ],
    );
  }
}
