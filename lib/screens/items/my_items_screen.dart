import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../l10n/app_localizations.dart';
import '../../models/superitem.dart';
import '../../models/item.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/item_service.dart';
import '../../widgets/item_card.dart';
import '../../widgets/language_selector_sheet.dart';
import 'upload_item_screen.dart';

class MyItemsScreen extends StatefulWidget {
  const MyItemsScreen({super.key});

  @override
  State<MyItemsScreen> createState() => MyItemsScreenState();
}

class MyItemsScreenState extends State<MyItemsScreen> {
  List<Superitem> _superitems = [];
  List<Item> _items = [];
  String _selectedSuperitem = 'all';
  final ScrollController _scrollController = ScrollController();

  int _currentPage = 1;
  int _totalPages = 1;
  int _totalCount = 0;
  final int _perPage = 100;

  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// Public method to refresh data (used by HomeScreen or parent)
  Future<void> refreshData() async {
    await _fetchItems(page: _currentPage, refreshSuperitems: true);
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);
    try {
      final items = await ItemService.getSuperitems(mine: true);
      if (!mounted) return;
      setState(() {
        _superitems = items;
      });
      await _fetchItems(page: 1, refreshSuperitems: false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _fetchItems({int? page, bool refreshSuperitems = true}) async {
    final targetPage = page ?? _currentPage;
    final doRefresh = refreshSuperitems;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final futures = <Future<dynamic>>[
        ItemService.getItems(
          mine: true,
          superitem: _selectedSuperitem != 'all' ? _selectedSuperitem : null,
          page: targetPage,
          limit: _perPage,
        ),
      ];
      if (doRefresh) {
        futures.add(ItemService.getSuperitems(mine: true));
      }

      final results = await Future.wait(futures);
      final res = results[0] as ItemsResult;
      final newItems = (doRefresh && results.length > 1)
          ? results[1] as List<Superitem>
          : null;

      if (!mounted) return;
      setState(() {
        _items = res.items;
        _currentPage = res.page;
        _totalPages = res.totalPages;
        _totalCount = res.total;
        if (newItems != null) {
          _superitems = newItems;
        }
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  void _onSuperitemSelected(String slug) {
    if (_selectedSuperitem == slug) return;
    setState(() {
      _selectedSuperitem = slug;
      _currentPage = 1;
    });
    _fetchItems(page: 1, refreshSuperitems: true);
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  String _getSuperName(Superitem item) {
    return item.localizedName(context);
  }

  Future<void> _openUploadScreen() async {
    final uploaded = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => UploadItemScreen(
          onUploaded: () => Navigator.pop(context, true),
        ),
      ),
    );
    if (uploaded == true) {
      refreshData();
      if (mounted) {
        Provider.of<AuthProvider>(context, listen: false).refreshUser();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final themeProvider = Provider.of<ThemeProvider>(context);

    // Calculate total items across all user superitems
    final totalUserUploads = _superitems.fold<int>(0, (sum, c) => sum + c.itemCount);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          context.tr('nav.my_items'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.language),
            tooltip: context.tr('nav.change_lang'),
            onPressed: () => LanguageSelectorSheet.show(context),
          ),
          IconButton(
            icon: Icon(themeProvider.isDarkMode ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
            tooltip: context.tr('nav.toggle_theme'),
            onPressed: () => themeProvider.toggleTheme(),
          ),
          IconButton(
            icon: const Icon(Icons.add_photo_alternate_outlined),
            tooltip: context.tr('item.btn_upload'),
            onPressed: _openUploadScreen,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // Superitem Selector Dropdown (matching PWA items.php)
          Padding(
            padding: const EdgeInsets.fromLTRB(16.0, 8.0, 16.0, 8.0),
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                ),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: (_selectedSuperitem == 'all' || _superitems.any((c) => c.slug == _selectedSuperitem))
                      ? _selectedSuperitem
                      : 'all',
                  isDense: true,
                  isExpanded: true,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : const Color(0xFF1E293B),
                  ),
                  icon: const Icon(Icons.arrow_drop_down, size: 22),
                  items: [
                    DropdownMenuItem<String>(
                      value: 'all',
                      child: Text('${context.tr('common.all')} ($totalUserUploads)'),
                    ),
                    ..._superitems.map((c) => DropdownMenuItem<String>(
                          value: c.slug,
                          child: Text('${_getSuperName(c)} (${c.itemCount})'),
                        )),
                  ],
                  onChanged: (val) {
                    if (val != null) _onSuperitemSelected(val);
                  },
                ),
              ),
            ),
          ),



          const Divider(height: 1),

          // Main Items Content
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => _fetchItems(page: _currentPage, refreshSuperitems: true),
              child: _buildItemContent(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItemContent() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.cloud_off, size: 54, color: Colors.grey),
              const SizedBox(height: 12),
              const Text(
                'Could not load your items',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: isDark ? Colors.grey[400] : Colors.grey),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                icon: const Icon(Icons.refresh),
                label: const Text('Try Again'),
                onPressed: () => _fetchItems(page: _currentPage, refreshSuperitems: true),
              ),
            ],
          ),
        ),
      );
    }

    if (_items.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('📂', style: TextStyle(fontSize: 54)),
              const SizedBox(height: 16),
              Text(
                context.tr('common.nothing_found'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 600 ? 3 : (constraints.maxWidth > 380 ? 2 : 1);
        final cardAspectRatio = crossAxisCount == 1 ? 0.86 : 0.63;
        return GridView.builder(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(12.0),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: cardAspectRatio,
          ),
          itemCount: _items.length,
          itemBuilder: (ctx, index) {
            return ItemCard(
              item: _items[index],
              items: _items,
              index: index,
              superitem: _selectedSuperitem != 'all' ? _selectedSuperitem : null,
              searchQuery: null,
              currentPage: _currentPage,
              totalPages: _totalPages,
              totalCount: _totalCount,
              perPage: _perPage,
              mine: true,
              onRefresh: () {
                _fetchItems(page: _currentPage, refreshSuperitems: true);
                if (mounted) {
                  Provider.of<AuthProvider>(context, listen: false).refreshUser();
                }
              },
            );
          },
        );
      },
    );
  }
}
