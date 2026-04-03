import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:http/http.dart' as http;

void main() {
  runApp(const MyApp());
}

class ApiClient {
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: '');

  final String baseUrl;

  ApiClient({String? baseUrl})
      : baseUrl = (baseUrl != null && baseUrl.isNotEmpty)
            ? baseUrl
            : (_envBaseUrl.isNotEmpty ? _envBaseUrl : _defaultBaseUrl);

  static String get _defaultBaseUrl {
    if (kIsWeb) return 'http://localhost:4000';

    if (defaultTargetPlatform == TargetPlatform.android) return 'http://10.0.2.2:4000';

    return 'http://localhost:4000';
  }

  String? token;

  Future<Map<String, dynamic>> register(String name, String email, String password) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'name': name, 'email': email, 'password': password}),
    );
    return _parseResponse(response);
  }

  Future<Map<String, dynamic>> login(String email, String password) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );
    return _parseResponse(response);
  }

  Future<List<dynamic>> fetchProducts() async {
    final response = await http.get(Uri.parse('$baseUrl/products'));
    final body = _parseResponse(response);
    return body as List<dynamic>;
  }

  Future<void> addToCart(String productId) async {
    await http.post(
      Uri.parse('$baseUrl/cart'),
      headers: _authHeaders(),
      body: jsonEncode({'productId': productId, 'quantity': 1}),
    ).then(_parseResponse);
  }

  Future<List<dynamic>> fetchCart() async {
    final response = await http.get(Uri.parse('$baseUrl/cart'), headers: _authHeaders());
    final body = _parseResponse(response);
    return body as List<dynamic>;
  }

  Map<String, String> _authHeaders() {
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  dynamic _parseResponse(http.Response response) {
    final body = response.body.isEmpty ? {} : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return body;
    }
    if (body is Map<String, dynamic> && body['message'] != null) {
      throw Exception(body['message']);
    }
    throw Exception('Ошибка API: ${response.statusCode}');
  }
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final api = ApiClient();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Shop App',
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue)),
      home: AuthScreen(api: api),
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.api});
  final ApiClient api;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  bool isRegister = false;
  bool loading = false;
  String? error;

  Future<void> submit() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final data = isRegister
          ? await widget.api.register(
              nameController.text.trim(),
              emailController.text.trim(),
              passwordController.text.trim(),
            )
          : await widget.api.login(
              emailController.text.trim(),
              passwordController.text.trim(),
            );

      widget.api.token = data['token'] as String?;
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => ShopScreen(api: widget.api)),
      );
    } catch (e) {
      setState(() => error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(isRegister ? 'Регистрация' : 'Вход')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            if (isRegister)
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Имя'),
              ),
            TextField(
              controller: emailController,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
            TextField(
              controller: passwordController,
              decoration: const InputDecoration(labelText: 'Пароль'),
              obscureText: true,
            ),
            const SizedBox(height: 12),
            if (error != null) Text(error!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: loading ? null : submit,
              child: Text(loading ? 'Загрузка...' : (isRegister ? 'Зарегистрироваться' : 'Войти')),
            ),
            TextButton(
              onPressed: loading ? null : () => setState(() => isRegister = !isRegister),
              child: Text(isRegister ? 'У меня уже есть аккаунт' : 'Создать аккаунт'),
            ),
          ],
        ),
      ),
    );
  }
}

class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key, required this.api});
  final ApiClient api;

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  List<dynamic> products = [];
  List<dynamic> cart = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    loadData();
  }

  Future<void> loadData() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final productsData = await widget.api.fetchProducts();
      final cartData = await widget.api.fetchCart();
      setState(() {
        products = productsData;
        cart = cartData;
      });
    } catch (e) {
      setState(() => error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      setState(() => loading = false);
    }
  }

  Future<void> onAddToCart(String productId) async {
    try {
      await widget.api.addToCart(productId);
      await loadData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Добавлено в корзину')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  int get totalItems {
    var sum = 0;
    for (final item in cart) {
      sum += (item['quantity'] as num).toInt();
    }
    return sum;
  }

  Future<void> openCart() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CartScreen(api: widget.api)),
    );
    await loadData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Каталог (в корзине: $totalItems)'),
        actions: [
          IconButton(
            tooltip: 'Корзина',
            onPressed: openCart,
            icon: const Icon(Icons.shopping_cart),
          ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? Center(child: Text(error!))
              : RefreshIndicator(
                  onRefresh: loadData,
                  child: ListView.builder(
                    itemCount: products.length,
                    itemBuilder: (context, index) {
                      final product = products[index] as Map<String, dynamic>;
                      return Card(
                        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        child: ListTile(
                          leading: const Icon(Icons.shopping_bag),
                          title: Text(product['name'] as String? ?? ''),
                          subtitle: Text(
                            '${product['description']}\n${product['price']} ₽',
                          ),
                          isThreeLine: true,
                          trailing: IconButton(
                            icon: const Icon(Icons.add_shopping_cart),
                            onPressed: () => onAddToCart(product['id'] as String),
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}

class CartScreen extends StatefulWidget {
  const CartScreen({super.key, required this.api});
  final ApiClient api;

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  List<dynamic> cart = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    loadCart();
  }

  Future<void> loadCart() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final data = await widget.api.fetchCart();
      setState(() => cart = data);
    } catch (e) {
      setState(() => error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  int get totalItems {
    var sum = 0;
    for (final item in cart) {
      sum += (item['quantity'] as num).toInt();
    }
    return sum;
  }

  num get totalPrice {
    num sum = 0;
    for (final item in cart) {
      final product = item['product'] as Map<String, dynamic>;
      final price = (product['price'] as num);
      final quantity = (item['quantity'] as num);
      sum += price * quantity;
    }
    return sum;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Корзина')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? Center(child: Text(error!))
              : cart.isEmpty
                  ? const Center(child: Text('Корзина пуста'))
                  : Column(
                      children: [
                        Expanded(
                          child: RefreshIndicator(
                            onRefresh: loadCart,
                            child: ListView.builder(
                              itemCount: cart.length,
                              itemBuilder: (context, index) {
                                final item = cart[index] as Map<String, dynamic>;
                                final product = item['product'] as Map<String, dynamic>;
                                final quantity = (item['quantity'] as num).toInt();
                                final price = (product['price'] as num);
                                final lineTotal = price * quantity;
                                return Card(
                                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  child: ListTile(
                                    leading: const Icon(Icons.shopping_bag),
                                    title: Text(product['name'] as String? ?? ''),
                                    subtitle: Text(
                                      '${product['price']} ₽ x $quantity = $lineTotal ₽',
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surfaceContainerHighest,
                          ),
                          child: Text(
                            'Итого: $totalItems шт. на $totalPrice ₽',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                      ],
                    ),
    );
  }
}
