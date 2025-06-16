import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';

class TawkChatScreen extends StatefulWidget {
  final String directChatLink;
  final String? visitorName;
  final String? visitorEmail;

  const TawkChatScreen({
    Key? key,
    required this.directChatLink,
    this.visitorName,
    this.visitorEmail,
  }) : super(key: key);

  @override
  State<TawkChatScreen> createState() => _TawkChatScreenState();
}

class _TawkChatScreenState extends State<TawkChatScreen> {
  InAppWebViewController? _webViewController;
  bool _isLoading = true;
  double _progress = 0;
  bool _hasError = false;
  String _errorMessage = '';
  Timer? _loadTimeoutTimer;

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _loadTimeoutTimer?.cancel();
    super.dispose();
  }

  void _startLoadingTimeout() {
    _loadTimeoutTimer?.cancel();
    _loadTimeoutTimer = Timer(const Duration(seconds: 15), () {
      if (_isLoading && _progress < 0.1 && mounted) {
        setState(() {
          _hasError = true;
          _isLoading = false;
          _errorMessage = "تعذر تحميل المحادثة. يرجى المحاولة مرة أخرى.";
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final backgroundColor = isDarkMode ? Colors.grey[900] : Colors.white;

    return Scaffold(
      appBar: AppBar(
        title: const Text('الدردشة المباشرة'),
        centerTitle: true,
        backgroundColor: primaryColor,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _retryLoading,
          ),
          IconButton(
            icon: const Icon(Icons.open_in_browser),
            onPressed: _openInExternalBrowser,
          ),
        ],
      ),
      body: Stack(
        children: [
          InAppWebView(
            initialUrlRequest: URLRequest(url: WebUri(_sanitizeUrl(widget.directChatLink))),
            initialOptions: InAppWebViewGroupOptions(
              crossPlatform: InAppWebViewOptions(
                useShouldOverrideUrlLoading: true,
                mediaPlaybackRequiresUserGesture: false,
                javaScriptEnabled: true,
                javaScriptCanOpenWindowsAutomatically: true,
                useOnLoadResource: true,
                clearCache: true,
                cacheEnabled: true,
                preferredContentMode: UserPreferredContentMode.MOBILE,
              ),
              android: AndroidInAppWebViewOptions(
                useHybridComposition: true,
                domStorageEnabled: true,
                databaseEnabled: true,
                clearSessionCache: true,
                builtInZoomControls: true,
                loadWithOverviewMode: true,
                useWideViewPort: true,
                safeBrowsingEnabled: false,
              ),
              ios: IOSInAppWebViewOptions(
                allowsInlineMediaPlayback: true,
                allowsBackForwardNavigationGestures: true,
                allowsLinkPreview: true,
                isFraudulentWebsiteWarningEnabled: false,
              ),
            ),
            onWebViewCreated: (controller) {
              print("WebView created");
              _webViewController = controller;
              
              // Enable debugging on Android
              if (Platform.isAndroid) {
                InAppWebViewController.setWebContentsDebuggingEnabled(true);
              }
              
              _startLoadingTimeout();
            },
            onLoadStart: (controller, url) {
              print('Page started loading: ${url?.toString()}');
              setState(() {
                _hasError = false;
                _isLoading = true;
              });
              _startLoadingTimeout();
            },
            onProgressChanged: (controller, progress) {
              print('Loading progress: $progress%');
              setState(() {
                _progress = progress / 100;
              });
              
              // Cancel timeout if we're making progress
              if (progress > 10) {
                _loadTimeoutTimer?.cancel();
              }
            },
            onLoadStop: (controller, url) async {
              print('Page finished loading: ${url?.toString()}');
              _loadTimeoutTimer?.cancel();
              
              setState(() {
                _isLoading = false;
              });
              
              // Give the page a moment to render properly
              Future.delayed(const Duration(milliseconds: 500), () {
                _injectTawkVisitorInfo();
              });
            },
            onLoadError: (controller, url, code, message) {
              print('Load error at ${url?.toString()}: Code $code - $message');
              _loadTimeoutTimer?.cancel();
              
              setState(() {
                _isLoading = false;
                _hasError = true;
                _errorMessage = 'حدث خطأ: $message';
              });
            },
            onLoadHttpError: (controller, url, statusCode, description) {
              print('HTTP error: $statusCode - $description');
              _loadTimeoutTimer?.cancel();
              
              setState(() {
                _isLoading = false;
                _hasError = true;
                _errorMessage = 'خطأ HTTP $statusCode: $description';
              });
            },
            onConsoleMessage: (controller, consoleMessage) {
              print('Console: ${consoleMessage.message}');
            },
            shouldOverrideUrlLoading: (controller, navigationAction) async {
              print('Navigation to: ${navigationAction.request.url}');
              return NavigationActionPolicy.ALLOW;
            },
          ),
          
          // Loading indicator
          if (_isLoading)
            Container(
              color: backgroundColor?.withOpacity(0.8),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(
                      value: _progress > 0 ? _progress : null,
                      color: primaryColor,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'جاري تحميل المحادثة... ${(_progress * 100).toStringAsFixed(0)}%',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: primaryColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            
          // Error view
          if (_hasError)
            Container(
              color: backgroundColor,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, size: 48, color: Colors.red),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24.0),
                      child: Text(
                        'حدث خطأ أثناء التحميل: $_errorMessage',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: _retryLoading,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      ),
                      child: const Text('إعادة المحاولة'),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _openInExternalBrowser,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      ),
                      child: const Text('فتح في المتصفح الخارجي'),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _injectTawkVisitorInfo() {
    if (_webViewController == null) return;
    
    // Try to check if page is ready
    _webViewController?.evaluateJavascript(source: 
      "document.readyState"
    ).then((value) {
      print("Document ready state: $value");
    }).catchError((error) {
      print("Error checking ready state: $error");
    });
    
    // Give Tawk.to time to initialize
    Future.delayed(const Duration(milliseconds: 800), () {
      final String visitorName = widget.visitorName ?? '';
      final String visitorEmail = widget.visitorEmail ?? '';
      
      if (visitorName.isNotEmpty || visitorEmail.isNotEmpty) {
        String script = '''
          try {
            if(typeof Tawk_API === 'undefined') {
              window.Tawk_API = {};
              window.Tawk_LoadStart = new Date();
              console.log("Created Tawk_API object");
            }
            
            window.Tawk_API.onLoad = function() {
              console.log("Tawk loaded successfully");
            };
            
            window.Tawk_API.visitor = {
              ${visitorName.isNotEmpty ? "name: '$visitorName'," : ""}
              ${visitorEmail.isNotEmpty ? "email: '$visitorEmail'," : ""}
            };
            console.log("Visitor info set:", JSON.stringify(window.Tawk_API.visitor));
            "success";
          } catch(e) {
            console.error("Error setting Tawk visitor info:", e);
            e.toString();
          }
        ''';
        
        _webViewController?.evaluateJavascript(source: script)
          .then((value) => print("Visitor script evaluation result: $value"))
          .catchError((error) => print("Error evaluating visitor script: $error"));
      }
    });
  }

  void _retryLoading() {
    setState(() {
      _isLoading = true;
      _hasError = false;
      _progress = 0;
    });
    
    _startLoadingTimeout();
    
    if (_webViewController != null) {
      print("Reloading WebView");
      _webViewController!.loadUrl(
        urlRequest: URLRequest(url: WebUri(_sanitizeUrl(widget.directChatLink)))
      );
    } else {
      print("WebViewController is null, cannot reload");
      setState(() {
        _webViewController = null;
      });
    }
  }

  void _openInExternalBrowser() async {
    final Uri uri = Uri.parse(_sanitizeUrl(widget.directChatLink));
    print("Opening in external browser: $uri");
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      print("Error launching URL: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('لا يمكن فتح المتصفح. يرجى المحاولة لاحقًا.'))
        );
      }
    }
  }

  String _sanitizeUrl(String url) {
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      return 'https://$url';
    }
    return url;
  }
}