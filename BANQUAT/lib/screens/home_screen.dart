import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import '../providers/cart_provider.dart';
import '../models/product.dart';
import '../widgets/product_item.dart';
import '../widgets/avatar_display.dart';
import 'cart_screen.dart';
import 'edit_product_screen.dart';
import 'history_screen.dart';
import 'voucher_screen.dart';
import 'profile_screen.dart';
import 'support_hub_screen.dart';
import 'admin_orders_screen.dart'; // ĐÃ THÊM LẠI: Import màn hình quản lý đơn hàng

enum SortOption {
  none,
  priceAsc,
  priceDesc,
}

class HomeScreen extends StatefulWidget {
  final String username;

  const HomeScreen({super.key, required this.username});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isAdmin = false;
  SortOption _sortOption = SortOption.none;
  String _userAvatar = '';
  String _selectedFrame = 'none';

  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _checkUserRole();
    _listenToUserUpdates();
    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text;
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _checkUserRole() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.email == null) return;
    const adminEmails = [
      'admin1@gmail.com',
      'admin2@gmail.com',
      'admin3@gmail.com'
    ];
    if (adminEmails.contains(user.email)) {
      if (mounted) setState(() => _isAdmin = true);
    }
  }

  void _listenToUserUpdates() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final userRef = FirebaseDatabase.instance.ref('users/${user.uid}');
    userRef.onValue.listen((event) {
      if (mounted && event.snapshot.exists) {
        final userData = event.snapshot.value as Map;
        setState(() {
          _userAvatar = userData['avatar'] ?? '';
          _selectedFrame = userData['frame'] ?? 'none';
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('CHỈ BÁN QUẠT'),
        actions: [
          PopupMenuButton<SortOption>(
              icon: const Icon(Icons.sort),
              onSelected: (v) => setState(() => _sortOption = v),
              itemBuilder: (c) => [
                    const PopupMenuItem(value: SortOption.priceAsc, child: Text('Giá: Tăng dần')),
                    const PopupMenuItem(value: SortOption.priceDesc, child: Text('Giá: Giảm dần')),
                  ]),
          IconButton(
              icon: const Icon(Icons.notifications),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (c) => const HistoryScreen()))),
          if (!_isAdmin)
            Consumer<CartProvider>(
                builder: (_, cart, ch) => Badge(
                    label: Text(cart.itemCount.toString()),
                    isLabelVisible: cart.itemCount > 0,
                    child: ch),
                child: IconButton(
                    icon: const Icon(Icons.shopping_cart),
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (c) => const CartScreen())))),
        ],
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            UserAccountsDrawerHeader(
              accountName: Text(widget.username),
              accountEmail: Text(_isAdmin ? 'Quản trị viên' : 'Người dùng'),
              currentAccountPicture: Transform.translate(
                offset: const Offset(0, -10),
                child: AvatarDisplay(avatarBase64: _userAvatar, frameRank: _selectedFrame),
              ),
            ),
            ListTile(
                leading: const Icon(Icons.person_outline),
                title: const Text('Tài khoản & Khung viền'),
                onTap: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).push(MaterialPageRoute(builder: (c) => const ProfileScreen()));
                }),
            ListTile(
              leading: const Icon(Icons.support_agent, color: Colors.blueAccent),
              title: const Text('Hỗ trợ'),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (ctx) => SupportHubScreen(isAdmin: _isAdmin)),
                );
              },
            ),
            // SỬA Ở ĐÂY: Bọc các mục của Admin trong Column
            if (_isAdmin)
              Column(
                children: [
                  ListTile(
                      leading: const Icon(Icons.card_giftcard),
                      title: const Text('Quản lý Voucher'),
                      onTap: () {
                        Navigator.of(context).pop();
                        Navigator.of(context).push(MaterialPageRoute(builder: (c) => const VoucherScreen()));
                      }),
                  // ĐÃ THÊM LẠI: Mục "Quản lý Đơn hàng"
                  ListTile(
                    leading: const Icon(Icons.assignment, color: Colors.green),
                    title: const Text('Quản lý Đơn hàng'),
                    onTap: () {
                      Navigator.of(context).pop();
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (ctx) => const AdminOrdersScreen()),
                      );
                    },
                  ),
                ],
              ),
            ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Đăng xuất'),
                onTap: () => FirebaseAuth.instance.signOut()),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                labelText: 'Tìm kiếm sản phẩm...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12.0),
                ),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                        },
                      )
                    : null,
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder(
              stream: FirebaseDatabase.instance.ref('products').onValue,
              builder: (ctx, productSnapshot) {
                if (productSnapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!productSnapshot.hasData || productSnapshot.data!.snapshot.value == null) {
                  return const Center(child: Text('Chưa có sản phẩm nào.'));
                }

                final productsData = productSnapshot.data!.snapshot.value as Map<dynamic, dynamic>;
                final List<Product> loadedProducts = [];
                productsData.forEach((productId, productData) {
                  if (productData is Map) {
                    loadedProducts.add(Product(
                      id: productId,
                      title: productData['title'] ?? '',
                      description: productData['description'] ?? '',
                      price: (productData['price'] as num? ?? 0).toDouble(),
                      imageUrl: productData['imageUrl'] ?? '',
                    ));
                  }
                });

                final displayedProducts = _searchQuery.isEmpty
                    ? loadedProducts
                    : loadedProducts.where((product) =>
                        product.title.toLowerCase().contains(_searchQuery.toLowerCase())).toList();

                if (_sortOption == SortOption.priceAsc) {
                  displayedProducts.sort((a, b) => a.price.compareTo(b.price));
                } else if (_sortOption == SortOption.priceDesc) {
                  displayedProducts.sort((a, b) => b.price.compareTo(a.price));
                }

                if (displayedProducts.isEmpty) {
                  return Center(child: Text(_searchQuery.isEmpty ? 'Chưa có sản phẩm nào.' : 'Không tìm thấy sản phẩm nào.'));
                }

                return StreamBuilder(
                  stream: FirebaseDatabase.instance.ref('orders').onValue,
                  builder: (ctx, orderSnapshot) {
                    final Map<String, int> salesCount = {};
                    if (orderSnapshot.hasData && orderSnapshot.data!.snapshot.value != null) {
                      final ordersData = orderSnapshot.data!.snapshot.value as Map<dynamic, dynamic>;
                      ordersData.forEach((key, value) {
                        if (value is Map && value['products'] is Map) {
                          (value['products'] as Map).forEach((prodId, prodData) {
                             if (prodData is Map && prodData['quantity'] is num) {
                                salesCount.update(prodId, (val) => val + (prodData['quantity'] as int),
                                    ifAbsent: () => (prodData['quantity'] as int));
                             }
                          });
                        }
                      });
                    }

                    return GridView.builder(
                      padding: const EdgeInsets.all(10.0),
                      itemCount: displayedProducts.length,
                      itemBuilder: (ctx, i) {
                        final product = displayedProducts[i];
                        final sold = salesCount[product.id] ?? 0;
                        return ProductItem(
                          product: product,
                          isAdmin: _isAdmin,
                          soldCount: sold,
                        );
                      },
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          childAspectRatio: 3 / 2.5,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: _isAdmin
          ? FloatingActionButton(
              child: const Icon(Icons.add),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (c) => const EditProductScreen())))
          : null,
    );
  }
}

