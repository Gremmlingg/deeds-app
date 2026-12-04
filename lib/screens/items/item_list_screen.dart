import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/api_config.dart';
import '../../l10n/app_localizations.dart';
import '../../models/superitem.dart';
import '../../models/item.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/item_service.dart';
import '../../services/share_service.dart';
import '../../services/storage_service.dart';
import '../../widgets/app_network_image.dart';
import '../../widgets/item_card.dart';
import '../../widgets/language_selector_sheet.dart';
import '../auth/login_screen.dart';
import '../auth/register_screen.dart';
import 'item_detail_screen.dart';
import 'watchlist_screen.dart';

class ItemListScreen extends StatefulWidget {
  const ItemListScreen({super.key});

  @override
  State<ItemListScreen> createState() => ItemListScreenState();
}

class ItemListScreenState extends State<ItemListScreen> {
  List<Superitem> _superitems = [];
  List<Item> _items = [];
  String _selectedSuperitem = ''; // empty represents All Items (matching index.php)
  String _searchQuery = '';
  String _descriptionQuery = '';
  String _startpageSection = 'all';
  final Map<String, String> _subitemFilters = {};
  final Map<String, TextEditingController> _subControllers = {};

  TextEditingController _getSubController(String key) {
    return _subControllers.putIfAbsent(key, () => TextEditingController(text: _subitemFilters[key] ?? ''));
  }

  final _searchController = TextEditingController();
  final _descController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ScrollController _filterScrollController = ScrollController();

  int _currentPage = 1;
  int _totalPages = 1;
  int _totalCount = 0;
  int _allItemCount = 0;
  int _perPage = 6;
  bool _isGridView = true;
  String _currentSort = 'newest';
  bool _isFilterDrawerOpen = false;

  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _descController.dispose();
    _scrollController.dispose();
    _filterScrollController.dispose();
    for (final c in _subControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// Public method to refresh both superitems (member counts) and items
  Future<void> refreshData() async {
    await _fetchItems(page: _currentPage, refreshSuperitems: true);
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);
    try {
      final items = await ItemService.getSuperitems();
      if (!mounted) return;
      int sumCount = ItemService.totalAllItems;
      if (sumCount <= 0 && items.isNotEmpty) {
        sumCount = items.fold<int>(0, (sum, c) => sum + c.itemCount);
      }
      setState(() {
        _superitems = items;
        _allItemCount = sumCount;
        // Default to All Items (empty slug) matching PWA index.php
        _selectedSuperitem = '';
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
          superitem: _selectedSuperitem.isNotEmpty ? _selectedSuperitem : null,
          search: _searchQuery.isNotEmpty ? _searchQuery : null,
          description: _descriptionQuery.isNotEmpty ? _descriptionQuery : null,
          sort: _currentSort,
          subFilters: _subitemFilters.isNotEmpty ? _subitemFilters : null,
          page: targetPage,
          limit: _perPage,
        ),
      ];
      if (doRefresh) {
        futures.add(ItemService.getSuperitems());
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
        _startpageSection = res.startpageSection;
        if (newItems != null) {
          _superitems = newItems;
          int sumCount = ItemService.totalAllItems;
          if (sumCount <= 0 && newItems.isNotEmpty) {
            sumCount = newItems.fold<int>(0, (sum, c) => sum + c.itemCount);
          }
          _allItemCount = sumCount;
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
      _subitemFilters.clear();
      _subControllers.forEach((_, c) => c.clear());
      _currentPage = 1;
    });
    _fetchItems(page: 1, refreshSuperitems: true);
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  void _onSearch(String query) {
    setState(() {
      _searchQuery = query.trim();
      _currentPage = 1;
    });
    _fetchItems(page: 1, refreshSuperitems: false);
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  void _onApplyDrawerFilters() {
    setState(() {
      _descriptionQuery = _descController.text.trim();
      _currentPage = 1;
    });
    _fetchItems(page: 1, refreshSuperitems: false);
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  void _onClearAllFilters() {
    setState(() {
      _searchController.clear();
      _descController.clear();
      _subControllers.forEach((_, c) => c.clear());
      _searchQuery = '';
      _descriptionQuery = '';
      _subitemFilters.clear();
      _currentPage = 1;
    });
    _fetchItems(page: 1, refreshSuperitems: false);
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  void _goToPage(int page) {
    if (page == _currentPage || page < 1 || page > _totalPages) return;
    _fetchItems(page: page, refreshSuperitems: false);
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  String _formatDate(String raw) {
    if (raw.isEmpty) return '';
    try {
      final dt = DateTime.parse(raw.replaceAll(' ', 'T'));
      const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      return '${months[dt.month - 1]} ${dt.day}, ${dt.year}';
    } catch (_) {
      return raw.split(' ').first;
    }
  }

  void _showServerDialog(BuildContext context) {
    final currentUrl = ApiConfig.baseUrl;
    final controller = TextEditingController(text: currentUrl);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.dns_outlined, color: Color(0xFF6366F1)),
            SizedBox(width: 8),
            Text('API Server Configuration', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Choose backend server or enter custom IP address for local testing:',
                style: TextStyle(fontSize: 12.5, color: Colors.grey),
              ),
              const SizedBox(height: 12),
              // Preset 1: Production
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: const Icon(Icons.cloud_done_outlined, color: Colors.green),
                title: const Text('deeds.at (Production)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                subtitle: const Text(ApiConfig.defaultProductionUrl, style: TextStyle(fontSize: 11)),
                onTap: () {
                  controller.text = ApiConfig.defaultProductionUrl;
                },
              ),
              // Preset 2: Local Dev LAN
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: const Icon(Icons.wifi, color: Colors.indigo),
                title: const Text('Local Dev LAN (WiFi)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                subtitle: const Text(ApiConfig.defaultLocalLanUrl, style: TextStyle(fontSize: 11)),
                onTap: () {
                  controller.text = ApiConfig.defaultLocalLanUrl;
                },
              ),
              // Preset 3: Android Emulator
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: const Icon(Icons.phone_android, color: Colors.orange),
                title: const Text('Android Emulator (10.0.2.2)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                subtitle: const Text(ApiConfig.defaultEmulatorUrl, style: TextStyle(fontSize: 11)),
                onTap: () {
                  controller.text = ApiConfig.defaultEmulatorUrl;
                },
              ),
              const Divider(height: 20),
              TextField(
                controller: controller,
                decoration: const InputDecoration(
                  labelText: 'API Base URL',
                  hintText: 'https://deeds.at/api',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(fontSize: 12.5),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(context.tr('common.cancel')),
          ),
          FilledButton(
            onPressed: () async {
              final newUrl = controller.text.trim();
              if (newUrl.isNotEmpty) {
                final messenger = ScaffoldMessenger.of(context);
                ApiConfig.baseUrl = newUrl;
                await StorageService.saveApiBaseUrl(ApiConfig.baseUrl);
                if (ctx.mounted) Navigator.pop(ctx);
                _fetchItems(page: 1, refreshSuperitems: true);
                messenger.showSnackBar(
                  SnackBar(content: Text('Server set to: ${ApiConfig.baseUrl}')),
                );
              }
            },
            child: const Text('Save & Reconnect'),
          ),
        ],
      ),
    );
  }

  Superitem _getCurrentSuperitem() {
    return _superitems.firstWhere(
      (c) => c.slug == _selectedSuperitem,
      orElse: () => Superitem(
        id: 0,
        slug: '',
        name: context.tr('common.all'),
        icon: '🌐',
        itemCount: _allItemCount,
      ),
    );
  }

  Widget _buildGuestWelcomeView(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Image.asset(
                'assets/icon.png',
                width: 80,
                height: 80,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              context.tr('home.welcome_guest_title'),
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              context.tr('home.welcome_guest_desc'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                );
              },
              child: Text(context.tr('nav.login')),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  context.tr('auth.no_account_yet'),
                  style: const TextStyle(fontSize: 13, color: Colors.grey),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const RegisterScreen()),
                    );
                  },
                  child: Text(
                    context.tr('nav.register'),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.2),
                ),
              ),
              child: Row(
                children: [
                  const Text('ℹ️ ', style: TextStyle(fontSize: 16)),
                  Expanded(
                    child: Text(
                      context.tr('auth.msg_admin_login_hint'),
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isGuestRestricted = (!auth.isAuthenticated && _startpageSection == 'authenticated') || _startpageSection == 'none';
    final currentSuper = _getCurrentSuperitem();
    final currentSuperLocalized = _selectedSuperitem.isEmpty
        ? context.tr('common.all')
        : currentSuper.localizedName(context);

    final int advancedFilterCount = (_descriptionQuery.isNotEmpty ? 1 : 0) + _subitemFilters.length;
    final bool hasActiveFilters = _searchQuery.isNotEmpty || _descriptionQuery.isNotEmpty || _subitemFilters.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isGuestRestricted
              ? context.tr('home.welcome_guest_title')
              : (_selectedSuperitem.isEmpty
                  ? '${context.tr('common.all')} ($_allItemCount)'
                  : '$currentSuperLocalized (${currentSuper.itemCount})'),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.dns_outlined),
            tooltip: 'API Server',
            onPressed: () => _showServerDialog(context),
          ),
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
            icon: const Icon(Icons.star_border, color: Color(0xFFFBBF24)),
            tooltip: context.tr('dashboard.watchlist_title'),
            onPressed: () async {
              final a = Provider.of<AuthProvider>(context, listen: false);
              if (!a.isAuthenticated) {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                );
                refreshData();
                return;
              }
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const WatchlistScreen()),
              );
              refreshData();
            },
          ),
        ],
      ),
      body: isGuestRestricted
          ? _buildGuestWelcomeView(context)
          : Column(
              children: [
                // 1. Top Controls Row: Category Dropdown, Grid/List view mode switcher, Sort Dropdown (matching PWA)
                _buildTopControlsRow(context),

                // 3. Search & Filter Toolbar Card (Flutter Style matching PWA)
                _buildSearchToolbarCard(context, currentSuper, advancedFilterCount),

                // 4. Collapsible Advanced Filter Drawer (if open)
                if (_isFilterDrawerOpen)
                  _buildAdvancedFilterDrawer(context, currentSuper),

                // 5. Active Filter Chips Row
                if (hasActiveFilters)
                  _buildActiveFilterChips(context),

                // 6. Section Header with Matching Count Info
                _buildSectionHeader(context, currentSuperLocalized),

                const Divider(height: 1),

                // 7. Main Content Feed (Grid / List)
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => _fetchItems(page: _currentPage, refreshSuperitems: true),
                    child: _buildItemContent(),
                  ),
                ),

                // 8. Pagination Controls Bar
                if (_items.isNotEmpty && _totalPages > 1)
                  _buildPaginationBar(),
              ],
            ),
    );
  }

  Widget _buildTopControlsRow(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final sortOptions = [
      {'key': 'newest', 'label': context.tr('sort.newest')},
      {'key': 'oldest', 'label': context.tr('sort.oldest')},
      {'key': 'title_asc', 'label': context.tr('sort.title_asc')},
      {'key': 'title_desc', 'label': context.tr('sort.title_desc')},
      {'key': 'images_desc', 'label': context.tr('sort.images_desc')},
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(14.0, 4.0, 14.0, 4.0),
      child: Row(
        children: [
          // Category selector popup/dropdown
          Expanded(
            child: Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                ),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedSuperitem,
                  isDense: true,
                  isExpanded: true,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : const Color(0xFF1E293B),
                  ),
                  icon: const Icon(Icons.arrow_drop_down, size: 20),
                  items: [
                    DropdownMenuItem<String>(
                      value: '',
                      child: Text('${context.tr('common.all')} ($_allItemCount)'),
                    ),
                    ..._superitems.map((c) => DropdownMenuItem<String>(
                          value: c.slug,
                          child: Text('${c.localizedName(context)} (${c.itemCount})'),
                        )),
                  ],
                  onChanged: (val) {
                    if (val != null) _onSuperitemSelected(val);
                  },
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),

          // View Mode Switcher (Grid vs List, matching PWA)
          Container(
            height: 38,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  onTap: () => setState(() => _isGridView = true),
                  borderRadius: const BorderRadius.horizontal(left: Radius.circular(9)),
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: _isGridView ? theme.primaryColor : Colors.transparent,
                      borderRadius: const BorderRadius.horizontal(left: Radius.circular(9)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('⊞', style: TextStyle(fontSize: 12, color: _isGridView ? Colors.white : null)),
                        const SizedBox(width: 3),
                        Text(
                          context.tr('common.grid'),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: _isGridView ? Colors.white : (isDark ? Colors.grey[300] : Colors.grey[700]),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                InkWell(
                  onTap: () => setState(() => _isGridView = false),
                  borderRadius: const BorderRadius.horizontal(right: Radius.circular(9)),
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: !_isGridView ? theme.primaryColor : Colors.transparent,
                      borderRadius: const BorderRadius.horizontal(right: Radius.circular(9)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('☰', style: TextStyle(fontSize: 12, color: !_isGridView ? Colors.white : null)),
                        const SizedBox(width: 3),
                        Text(
                          context.tr('common.list'),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: !_isGridView ? Colors.white : (isDark ? Colors.grey[300] : Colors.grey[700]),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // Sort Dropdown
          Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
              ),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _currentSort,
                isDense: true,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white : const Color(0xFF1E293B),
                ),
                icon: const Icon(Icons.swap_vert, size: 18),
                items: sortOptions.map((opt) {
                  return DropdownMenuItem<String>(
                    value: opt['key'],
                    child: Text(opt['label']!),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null && val != _currentSort) {
                    setState(() {
                      _currentSort = val;
                      _currentPage = 1;
                    });
                    _fetchItems(page: 1, refreshSuperitems: false);
                  }
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchToolbarCard(BuildContext context, Superitem currentSuper, int advancedFilterCount) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final hintText = context.tr('items.filter_title');

    return Padding(
      padding: const EdgeInsets.fromLTRB(14.0, 4.0, 14.0, 4.0),
      child: Container(
        padding: const EdgeInsets.all(4.0),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              offset: const Offset(0, 1),
              blurRadius: 4,
            ),
          ],
        ),
        child: Row(
          children: [
            // Title input
            Expanded(
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: hintText,
                  hintStyle: const TextStyle(fontSize: 12.5),
                  prefixIcon: const Icon(Icons.search, size: 18),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 16),
                          onPressed: () {
                            _searchController.clear();
                            _onSearch('');
                          },
                        )
                      : null,
                  contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                  border: InputBorder.none,
                  isDense: true,
                ),
                style: const TextStyle(fontSize: 13),
                onChanged: (v) => setState(() {}),
                onSubmitted: _onSearch,
              ),
            ),

            // Advanced filter toggle button '+'
            InkWell(
              onTap: () {
                setState(() => _isFilterDrawerOpen = !_isFilterDrawerOpen);
              },
              borderRadius: BorderRadius.circular(8),
              child: Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: (_isFilterDrawerOpen || advancedFilterCount > 0)
                      ? theme.primaryColor
                      : (isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '+',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: (_isFilterDrawerOpen || advancedFilterCount > 0)
                            ? Colors.white
                            : (isDark ? Colors.grey[200] : const Color(0xFF334155)),
                      ),
                    ),
                    if (advancedFilterCount > 0) ...[
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: Colors.redAccent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$advancedFilterCount',
                          style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAdvancedFilterDrawer(BuildContext context, Superitem currentSuper) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final curYear = DateTime.now().year + 1;
    final years = List<int>.generate(curYear - 1949, (i) => curYear - i);

    final bool hasActiveFilters = _searchQuery.isNotEmpty ||
        _descriptionQuery.isNotEmpty ||
        _subitemFilters.isNotEmpty ||
        _descController.text.trim().isNotEmpty;

    final bool hasSubitems = currentSuper.subitems.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14.0, 4.0, 14.0, 4.0),
      child: Container(
        height: hasSubitems ? 550 : null,
        padding: const EdgeInsets.all(12.0),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Description input
            Padding(
              padding: const EdgeInsets.only(top: 4.0),
              child: TextField(
                controller: _descController,
                maxLength: 100,
                decoration: InputDecoration(
                  labelText: context.tr('items.filter_desc'),
                  labelStyle: const TextStyle(fontSize: 12),
                  hintText: context.tr('items.filter_desc'),
                  prefixIcon: const Icon(Icons.description_outlined, size: 18),
                  contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  isDense: true,
                  counterText: '',
                ),
                style: const TextStyle(fontSize: 12.5),
              ),
            ),

            // Dynamic Subitem inputs if a category is selected and has subitems
            if (hasSubitems) ...[
              const SizedBox(height: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(10.0, 8.0, 6.0, 8.0),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF0F172A) : Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Scrollbar(
                    controller: _filterScrollController,
                    thumbVisibility: true,
                    child: SingleChildScrollView(
                      controller: _filterScrollController,
                      padding: const EdgeInsets.fromLTRB(0, 10.0, 6.0, 6.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          () {
                            final filterableSubs = currentSuper.subitems.where((s) => !s.isUrl).toList();
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (int i = 0; i < filterableSubs.length; i++) ...[
                                  if (i > 0) const SizedBox(height: 8),
                                  _buildSubitemFilterRow(context, filterableSubs[i], isDark, years),
                                ],
                              ],
                            );
                          }(),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],

            const SizedBox(height: 10),

            // Action buttons row: Search & Clear
            Row(
              children: [
                FilledButton.icon(
                  icon: const Icon(Icons.search, size: 14),
                  label: Text(context.tr('common.search'), style: const TextStyle(fontSize: 12)),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () {
                    setState(() => _isFilterDrawerOpen = false);
                    _onApplyDrawerFilters();
                  },
                ),
                if (hasActiveFilters) ...[
                  const SizedBox(width: 8),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () {
                      _onClearAllFilters();
                      setState(() => _isFilterDrawerOpen = false);
                    },
                    child: Text(context.tr('home.btn_clear_search'), style: const TextStyle(fontSize: 12)),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubitemFilterRow(
    BuildContext context,
    SubitemDef sub,
    bool isDark,
    List<int> years,
  ) {
    if (sub.isUrl) {
      return const SizedBox.shrink();
    }
    final subLabel = sub.localizedName(context);
    final unitStr = sub.unit.isNotEmpty ? ' (${sub.unit})' : '';

    if (sub.fieldType == 'number') {
      final minKey = 'sub_${sub.fieldKey}_min';
      final maxKey = 'sub_${sub.fieldKey}_max';
      return Row(
        children: [
          Expanded(
            child: TextField(
              controller: _getSubController(minKey),
              decoration: InputDecoration(
                labelText: '${context.tr('filter.min')} $subLabel$unitStr',
                labelStyle: const TextStyle(fontSize: 10.5),
                hintText: context.tr('filter.min'),
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(fontSize: 11),
              onChanged: (v) {
                if (v.trim().isEmpty) {
                  _subitemFilters.remove(minKey);
                } else {
                  _subitemFilters[minKey] = v.trim();
                }
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _getSubController(maxKey),
              decoration: InputDecoration(
                labelText: '${context.tr('filter.max')} $subLabel$unitStr',
                labelStyle: const TextStyle(fontSize: 10.5),
                hintText: context.tr('filter.max'),
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(fontSize: 11),
              onChanged: (v) {
                if (v.trim().isEmpty) {
                  _subitemFilters.remove(maxKey);
                } else {
                  _subitemFilters[maxKey] = v.trim();
                }
              },
            ),
          ),
        ],
      );
    }

    if (sub.isBoolean) {
      final key = 'sub_${sub.fieldKey}';
      final currentVal = _subitemFilters[key] ?? '';
      final validBool = (currentVal == '1' || currentVal == '0') ? currentVal : '';
      return DropdownButtonFormField<String>(
        key: ValueKey('${key}_$validBool'),
        initialValue: validBool,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: subLabel,
          labelStyle: const TextStyle(fontSize: 10.5),
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        ),
        style: TextStyle(fontSize: 11, color: isDark ? Colors.white : Colors.black87),
        items: [
          DropdownMenuItem(value: '', child: Text('-- ${context.tr('filter.any')} --', style: const TextStyle(fontSize: 11))),
          DropdownMenuItem(value: '1', child: Text(context.tr('common.yes'), style: const TextStyle(fontSize: 11))),
          DropdownMenuItem(value: '0', child: Text(context.tr('common.no'), style: const TextStyle(fontSize: 11))),
        ],
        onChanged: (v) {
          setState(() {
            if (v == null || v.isEmpty) {
              _subitemFilters.remove(key);
            } else {
              _subitemFilters[key] = v;
            }
          });
        },
      );
    }

    if (sub.isSelect) {
      final key = 'sub_${sub.fieldKey}';
      final options = sub.optionsList.toSet().toList();
      final currentVal = _subitemFilters[key] ?? '';
      final validVal = options.contains(currentVal) ? currentVal : '';
      return DropdownButtonFormField<String>(
        key: ValueKey('${key}_$validVal'),
        initialValue: validVal,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: subLabel,
          labelStyle: const TextStyle(fontSize: 10.5),
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        ),
        style: TextStyle(fontSize: 11, color: isDark ? Colors.white : Colors.black87),
        items: [
          DropdownMenuItem(value: '', child: Text('-- ${context.tr('filter.any')} --', style: const TextStyle(fontSize: 11))),
          ...options.map((opt) => DropdownMenuItem(
                value: opt,
                child: Text(sub.localizedOption(context, opt), style: const TextStyle(fontSize: 11)),
              )),
        ],
        onChanged: (v) {
          setState(() {
            if (v == null || v.isEmpty) {
              _subitemFilters.remove(key);
            } else {
              _subitemFilters[key] = v;
            }
          });
        },
      );
    }

    if (sub.fieldType == 'year') {
      final minKey = 'sub_${sub.fieldKey}_min';
      final maxKey = 'sub_${sub.fieldKey}_max';
      final curMin = _subitemFilters[minKey] ?? '';
      final validMin = years.any((y) => '$y' == curMin) ? curMin : '';
      final curMax = _subitemFilters[maxKey] ?? '';
      final validMax = years.any((y) => '$y' == curMax) ? curMax : '';

      return Row(
        children: [
          Expanded(
            child: DropdownButtonFormField<String>(
              key: ValueKey('${minKey}_$validMin'),
              initialValue: validMin,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: '${context.tr('filter.from_year')} $subLabel',
                labelStyle: const TextStyle(fontSize: 10.5),
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
              style: TextStyle(fontSize: 11, color: isDark ? Colors.white : Colors.black87),
              items: [
                DropdownMenuItem(value: '', child: Text('-- ${context.tr('filter.any')} --', style: const TextStyle(fontSize: 11))),
                ...years.map((y) => DropdownMenuItem(value: '$y', child: Text('$y', style: const TextStyle(fontSize: 11)))),
              ],
              onChanged: (v) {
                setState(() {
                  if (v == null || v.isEmpty) {
                    _subitemFilters.remove(minKey);
                  } else {
                    _subitemFilters[minKey] = v;
                  }
                });
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonFormField<String>(
              key: ValueKey('${maxKey}_$validMax'),
              initialValue: validMax,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: '${context.tr('filter.to_year')} $subLabel',
                labelStyle: const TextStyle(fontSize: 10.5),
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
              style: TextStyle(fontSize: 11, color: isDark ? Colors.white : Colors.black87),
              items: [
                DropdownMenuItem(value: '', child: Text('-- ${context.tr('filter.any')} --', style: const TextStyle(fontSize: 11))),
                ...years.map((y) => DropdownMenuItem(value: '$y', child: Text('$y', style: const TextStyle(fontSize: 11)))),
              ],
              onChanged: (v) {
                setState(() {
                  if (v == null || v.isEmpty) {
                    _subitemFilters.remove(maxKey);
                  } else {
                    _subitemFilters[maxKey] = v;
                  }
                });
              },
            ),
          ),
        ],
      );
    }

    if (sub.fieldType == 'year_month') {
      final minKey = 'sub_${sub.fieldKey}_min';
      final maxKey = 'sub_${sub.fieldKey}_max';
      return Row(
        children: [
          Expanded(
            child: TextField(
              controller: _getSubController(minKey),
              maxLength: 7,
              decoration: InputDecoration(
                labelText: '${context.tr('filter.from')} $subLabel',
                labelStyle: const TextStyle(fontSize: 10.5),
                hintText: 'YYYY',
                counterText: '',
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
              style: const TextStyle(fontSize: 11),
              onChanged: (v) {
                if (v.trim().isEmpty) {
                  _subitemFilters.remove(minKey);
                } else {
                  _subitemFilters[minKey] = v.trim();
                }
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _getSubController(maxKey),
              maxLength: 7,
              decoration: InputDecoration(
                labelText: '${context.tr('filter.to')} $subLabel',
                labelStyle: const TextStyle(fontSize: 10.5),
                hintText: 'YYYY',
                counterText: '',
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
              style: const TextStyle(fontSize: 11),
              onChanged: (v) {
                if (v.trim().isEmpty) {
                  _subitemFilters.remove(maxKey);
                } else {
                  _subitemFilters[maxKey] = v.trim();
                }
              },
            ),
          ),
        ],
      );
    }

    if (sub.fieldType == 'date') {
      final minKey = 'sub_${sub.fieldKey}_min';
      final maxKey = 'sub_${sub.fieldKey}_max';
      return Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () async {
                final cur = DateTime.tryParse(_subitemFilters[minKey] ?? '') ?? DateTime.now();
                final picked = await showDatePicker(
                  context: context,
                  initialDate: cur,
                  firstDate: DateTime(1950),
                  lastDate: DateTime(DateTime.now().year + 5),
                );
                if (picked != null) {
                  final str = '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                  setState(() {
                    _subitemFilters[minKey] = str;
                    _getSubController(minKey).text = str;
                  });
                }
              },
              child: IgnorePointer(
                child: TextField(
                  controller: _getSubController(minKey),
                  decoration: InputDecoration(
                    labelText: '${context.tr('filter.from')} $subLabel',
                    labelStyle: const TextStyle(fontSize: 10.5),
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    suffixIcon: const Icon(Icons.calendar_today, size: 14),
                  ),
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: InkWell(
              onTap: () async {
                final cur = DateTime.tryParse(_subitemFilters[maxKey] ?? '') ?? DateTime.now();
                final picked = await showDatePicker(
                  context: context,
                  initialDate: cur,
                  firstDate: DateTime(1950),
                  lastDate: DateTime(DateTime.now().year + 5),
                );
                if (picked != null) {
                  final str = '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                  setState(() {
                    _subitemFilters[maxKey] = str;
                    _getSubController(maxKey).text = str;
                  });
                }
              },
              child: IgnorePointer(
                child: TextField(
                  controller: _getSubController(maxKey),
                  decoration: InputDecoration(
                    labelText: '${context.tr('filter.to')} $subLabel',
                    labelStyle: const TextStyle(fontSize: 10.5),
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    suffixIcon: const Icon(Icons.calendar_today, size: 14),
                  ),
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ),
          ),
        ],
      );
    }

    // Default text input
    final key = 'sub_${sub.fieldKey}';
    return TextField(
      controller: _getSubController(key),
      decoration: InputDecoration(
        labelText: subLabel,
        labelStyle: const TextStyle(fontSize: 10.5),
        hintText: context.tr('common.search'),
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
      style: const TextStyle(fontSize: 11),
      onChanged: (v) {
        if (v.trim().isEmpty) {
          _subitemFilters.remove(key);
        } else {
          _subitemFilters[key] = v.trim();
        }
      },
    );
  }

  Widget _buildActiveFilterChips(BuildContext context) {
    final currentSuper = _getCurrentSuperitem();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 2.0),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            if (_searchQuery.isNotEmpty) ...[
              Chip(
                avatar: const Icon(Icons.search, size: 13),
                label: Text(context.tr('home.chip_title', {'q': _searchQuery}), style: const TextStyle(fontSize: 11)),
                deleteIcon: const Icon(Icons.close, size: 13),
                onDeleted: () {
                  _searchController.clear();
                  _onSearch('');
                },
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
              ),
              const SizedBox(width: 6),
            ],
            if (_descriptionQuery.isNotEmpty) ...[
              Chip(
                avatar: const Icon(Icons.description, size: 13),
                label: Text(context.tr('home.chip_desc', {'q': _descriptionQuery}), style: const TextStyle(fontSize: 11)),
                deleteIcon: const Icon(Icons.close, size: 13),
                onDeleted: () {
                  _descController.clear();
                  setState(() => _descriptionQuery = '');
                  _fetchItems(page: 1, refreshSuperitems: false);
                },
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
              ),
              const SizedBox(width: 6),
            ],
            ..._subitemFilters.entries.map((e) {
              final key = e.key;
              final val = e.value;

              // Find matching SubitemDef
              SubitemDef? matchedDef;
              for (final s in currentSuper.subitems) {
                if (key == 'sub_${s.fieldKey}_min' || key == 'sub_${s.fieldKey}_max' || key == 'sub_${s.fieldKey}') {
                  matchedDef = s;
                  break;
                }
              }

              String chipText;
              if (matchedDef != null) {
                final fLabel = matchedDef.localizedName(context);
                final fUnit = matchedDef.unit.isNotEmpty ? ' ${matchedDef.unit}' : '';
                if (key.endsWith('_min')) {
                  chipText = '$fLabel ≥ $val$fUnit';
                } else if (key.endsWith('_max')) {
                  chipText = '$fLabel ≤ $val$fUnit';
                } else if (matchedDef.isBoolean) {
                  final boolLabel = (val == '1' || val.toLowerCase() == 'yes' || val.toLowerCase() == 'true')
                      ? context.tr('common.yes')
                      : context.tr('common.no');
                  chipText = '$fLabel: $boolLabel';
                } else if (matchedDef.isSelect) {
                  final optLabel = matchedDef.localizedOption(context, val);
                  chipText = '$fLabel: $optLabel';
                } else {
                  chipText = '$fLabel: "$val"';
                }
              } else {
                String label = key.replaceAll('sub_', '');
                if (key.endsWith('_min')) {
                  label = '${label.replaceAll('_min', '')} ≥';
                } else if (key.endsWith('_max')) {
                  label = '${label.replaceAll('_max', '')} ≤';
                } else {
                  label = '$label:';
                }
                chipText = '$label $val';
              }

              return Padding(
                padding: const EdgeInsets.only(right: 6.0),
                child: Chip(
                  label: Text(chipText, style: const TextStyle(fontSize: 11)),
                  deleteIcon: const Icon(Icons.close, size: 13),
                  onDeleted: () {
                    setState(() {
                      _subitemFilters.remove(key);
                      _subControllers[key]?.clear();
                    });
                    _fetchItems(page: 1, refreshSuperitems: false);
                  },
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                ),
              );
            }),
            ActionChip(
              label: Text(
                context.tr('common.reset'),
                style: const TextStyle(fontSize: 10.5, color: Colors.redAccent, fontWeight: FontWeight.bold),
              ),
              onPressed: _onClearAllFilters,
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String currentSuperLocalized) {
    final startItem = (_currentPage - 1) * _perPage + 1;
    final endItem = (_currentPage - 1) * _perPage + _items.length;

    String matchingText;
    if (_totalCount > _perPage) {
      matchingText = 'Showing $startItem - $endItem of $_totalCount matching • Page $_currentPage/$_totalPages';
    } else {
      matchingText = 'Showing $_totalCount ${_totalCount == 1 ? context.tr('common.image') : context.tr('common.images')}';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            currentSuperLocalized,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          Text(
            matchingText,
            style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  Widget _buildItemContent() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(12.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.cloud_off, size: 36, color: Colors.grey),
              const SizedBox(height: 6),
              Text(
                context.tr('common.error'),
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                icon: const Icon(Icons.refresh, size: 16),
                label: Text(context.tr('common.retry')),
                onPressed: () => _fetchItems(page: _currentPage, refreshSuperitems: true),
              ),
            ],
          ),
        ),
      );
    }

    if (_items.isEmpty) {
      final bool hasActiveFilter = _searchQuery.isNotEmpty || _descriptionQuery.isNotEmpty || _subitemFilters.isNotEmpty;

      if (!hasActiveFilter) {
        return Center(
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(32.0),
            child: Text(
              context.tr('home.no_published'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
          ),
        );
      }

      final currentSuper = _getCurrentSuperitem();
      final currentSuperLocalized = _selectedSuperitem.isEmpty ? context.tr('common.all') : currentSuper.localizedName(context);

      return Center(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                '🔍',
                style: TextStyle(fontSize: 54),
              ),
              const SizedBox(height: 16),
              Text(
                context.tr('home.no_matching', {'superitem': currentSuperLocalized, 'items': 'uploads'}),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                context.tr('home.empty_filter_sub'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey, fontSize: 13),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                icon: const Icon(Icons.clear, size: 16),
                label: Text(context.tr('common.reset')),
                onPressed: _onClearAllFilters,
              ),
            ],
          ),
        ),
      );
    }

    // Grid or List layout for phones and tablets
    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 600 ? 3 : (constraints.maxWidth > 380 ? 2 : 1);
        final cardAspectRatio = crossAxisCount == 1 ? 0.86 : 0.63;

        return GestureDetector(
          onHorizontalDragEnd: (details) {
            if (details.primaryVelocity != null) {
              if (details.primaryVelocity! < -250 && _currentPage < _totalPages && !_isLoading) {
                // Swiped Left -> Next page
                _goToPage(_currentPage + 1);
              } else if (details.primaryVelocity! > 250 && _currentPage > 1 && !_isLoading) {
                // Swiped Right -> Previous page
                _goToPage(_currentPage - 1);
              }
            }
          },
          child: _isGridView
              ? GridView.builder(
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
                      superitem: _selectedSuperitem,
                      searchQuery: _searchQuery,
                      currentPage: _currentPage,
                      totalPages: _totalPages,
                      totalCount: _totalCount,
                      perPage: _perPage,
                      onRefresh: () => _fetchItems(page: _currentPage, refreshSuperitems: true),
                    );
                  },
                )
              : ListView.builder(
                  controller: _scrollController,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(vertical: 6.0),
                  itemCount: _items.length,
                  itemBuilder: (ctx, index) {
                    return _buildListItem(_items[index], index);
                  },
                ),
        );
      },
    );
  }

  Future<void> _handleListWatchlistTap(Item item) async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    if (!auth.isAuthenticated) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
      refreshData();
      return;
    }
    try {
      final nowIn = await ItemService.toggleWatchlist(item.id);
      _fetchItems(page: _currentPage, refreshSuperitems: false);
      if (!mounted) return;
      final msg = nowIn
          ? context.tr('upload.added_to_watchlist')
          : context.tr('upload.removed_from_watchlist');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          duration: const Duration(seconds: 1),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Watchlist error: $e')),
      );
    }
  }

  Future<void> _handleListShareTap(Item item) async {
    final shareUrl = '${ApiConfig.serverRoot}/item_details.php?id=${item.id}';
    final shareText = '${item.title}\n$shareUrl';
    final success = await ShareService.share(
      text: shareText,
      subject: item.title,
    );
    if (mounted && success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.tr('common.copied')),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Widget _buildListSubitemRow(Item item, bool isDark) {
    final displayed = item.subitems.where((s) => s.value.trim().isNotEmpty).toList();
    if (displayed.isEmpty) return const SizedBox.shrink();

    final first = displayed.first;
    final extraCount = displayed.length - 1;
    final caption = first.localizedName(context);
    final valueText = first.isUrl ? first.displayUrl : first.localizedValue(context);

    final pillBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final pillBorder = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final mutedColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final mainColor = isDark ? const Color(0xFFE2E8F0) : const Color(0xFF1E293B);

    return Padding(
      padding: const EdgeInsets.only(top: 4.0),
      child: Row(
        children: [
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: pillBg,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: pillBorder, width: 0.8),
              ),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '$caption: ',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w500,
                        color: mutedColor,
                      ),
                    ),
                    TextSpan(
                      text: valueText,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        color: mainColor,
                      ),
                    ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          if (extraCount > 0) ...[
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: pillBg,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: pillBorder, width: 0.8),
              ),
              child: Text(
                '+$extraCount',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: mutedColor,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildListActionButton({
    required String tooltip,
    required VoidCallback onTap,
    required Widget icon,
    required bool isDark,
    bool highlighted = false,
  }) {
    final bgColor = highlighted
        ? const Color(0xFFF59E0B).withValues(alpha: 0.15)
        : (isDark ? const Color(0xFF1E293B) : Colors.white);
    final borderColor = highlighted
        ? const Color(0xFFF59E0B)
        : (isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1));

    return Tooltip(
      message: tooltip,
      child: Material(
        color: bgColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(color: borderColor, width: 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: SizedBox(
            width: 30,
            height: 28,
            child: Center(child: icon),
          ),
        ),
      ),
    );
  }

  Widget _buildListItem(Item item, int index) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final superDisplay = item.localizedSuperitem(context);
    final formattedDate = _formatDate(item.createdAt);
    final borderColor = isDark ? const Color(0xFF24324A) : Colors.grey[200]!;
    final barBg = isDark ? const Color(0xFF1A2538) : const Color(0xFFF8FAFC);

    return Card(
      elevation: 1.5,
      margin: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 5.0),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ItemDetailScreen(
                    itemId: item.id,
                    items: _items,
                    initialIndex: index,
                    superitem: _selectedSuperitem,
                    searchQuery: _searchQuery,
                    currentPage: _currentPage,
                    totalPages: _totalPages,
                    totalCount: _totalCount,
                    perPage: _perPage,
                  ),
                ),
              );
              _fetchItems(page: _currentPage, refreshSuperitems: true);
            },
            child: Padding(
              padding: const EdgeInsets.all(10.0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Image Thumbnail (16:10 ratio, 120px width)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 120,
                      height: 82,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          AppNetworkImage(
                            imageUrl: item.thumbnailUrl,
                            fallbackUrl: item.coverImageUrl,
                            fit: BoxFit.cover,
                            placeholder: Container(
                              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
                              child: const Icon(Icons.image_outlined, color: Colors.grey),
                            ),
                            errorWidget: Container(
                              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
                              child: const Icon(Icons.photo, color: Colors.grey),
                            ),
                          ),
                          // Pill overlay top-left
                          Positioned(
                            top: 4,
                            left: 4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                superDisplay,
                                style: const TextStyle(fontSize: 8.5, fontWeight: FontWeight.bold, color: Colors.white),
                              ),
                            ),
                          ),
                          // Image count bottom-right (without icon, matching PWA)
                          Positioned(
                            bottom: 4,
                            right: 4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '${item.imageCount} ${item.imageCount == 1 ? context.tr('common.image') : context.tr('common.images')}',
                                style: const TextStyle(fontSize: 8.5, color: Colors.white, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Info Column
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Title
                        Text(
                          item.title,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),

                        // Description Preview (2 lines matching PWA)
                        Text(
                          item.description.trim().isNotEmpty
                              ? item.description
                              : context.tr('home.no_description'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: isDark ? Colors.grey[400] : Colors.grey[600],
                          ),
                        ),

                        // Single-line Subitem Pill with caption + extra count
                        _buildListSubitemRow(item, isDark),

                        if (formattedDate.isNotEmpty) ...[
                          const SizedBox(height: 5),
                          Text(
                            formattedDate,
                            style: TextStyle(
                              fontSize: 10,
                              color: isDark ? Colors.grey[400] : Colors.grey[600],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Bottom Publisher & Watch/Share Action Bar (matching PWA .item-card-publisher-bar)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: barBg,
              border: Border(top: BorderSide(color: borderColor)),
            ),
            child: Row(
              children: [
                ClipOval(
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: (item.authorAvatarUrl != null && item.authorAvatarUrl!.isNotEmpty)
                        ? AppNetworkImage(
                            imageUrl: item.authorAvatarUrl!,
                            fit: BoxFit.cover,
                            placeholder: _buildListAvatarInitial(item, isDark, theme),
                            errorWidget: _buildListAvatarInitial(item, isDark, theme),
                          )
                        : _buildListAvatarInitial(item, isDark, theme),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    item.authorNickname,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: isDark ? Colors.grey[300] : Colors.grey[700],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _buildListActionButton(
                  tooltip: item.inWatchlist
                      ? context.tr('upload.in_watchlist')
                      : context.tr('upload.add_watchlist'),
                  onTap: () => _handleListWatchlistTap(item),
                  isDark: isDark,
                  highlighted: item.inWatchlist,
                  icon: Icon(
                    item.inWatchlist ? Icons.star : Icons.star_border,
                    size: 16,
                    color: item.inWatchlist
                        ? const Color(0xFFF59E0B)
                        : (isDark ? Colors.grey[400] : Colors.grey[600]),
                  ),
                ),
                const SizedBox(width: 6),
                _buildListActionButton(
                  tooltip: context.tr('upload.btn_share'),
                  onTap: () => _handleListShareTap(item),
                  isDark: isDark,
                  icon: Icon(
                    Icons.share_outlined,
                    size: 15,
                    color: isDark ? Colors.grey[300] : Colors.grey[700],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaginationBar() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 6.0),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        border: Border(
          top: BorderSide(
            color: isDark ? const Color(0xFF24324A) : Colors.grey[200]!,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Previous button
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                visualDensity: VisualDensity.compact,
              ),
              onPressed: (_currentPage > 1 && !_isLoading) ? () => _goToPage(_currentPage - 1) : null,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.chevron_left, size: 16),
                  Text(context.tr('home.pager_prev'), style: const TextStyle(fontSize: 11.5)),
                ],
              ),
            ),

            // Numbered Page Buttons
            Flexible(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: _buildPageNumberWidgets(theme),
                ),
              ),
            ),

            // Next button
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                visualDensity: VisualDensity.compact,
              ),
              onPressed: (_currentPage < _totalPages && !_isLoading) ? () => _goToPage(_currentPage + 1) : null,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(context.tr('home.pager_next'), style: const TextStyle(fontSize: 11.5)),
                  const Icon(Icons.chevron_right, size: 16),
                ],
              ),
            ),

            // Per page switcher button (4 / 6 / 12)
            InkWell(
              onTap: () {
                setState(() {
                  _perPage = (_perPage == 6) ? 12 : (_perPage == 12 ? 4 : 6);
                  _currentPage = 1;
                });
                _fetchItems(page: 1, refreshSuperitems: false);
              },
              borderRadius: BorderRadius.circular(6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.withValues(alpha: 0.3)),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '$_perPage/p',
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildListAvatarInitial(Item item, bool isDark, ThemeData theme) {
    return Container(
      color: isDark ? const Color(0xFF334155) : theme.primaryColor.withValues(alpha: 0.2),
      alignment: Alignment.center,
      child: Text(
        item.authorNickname.isNotEmpty ? item.authorNickname[0].toUpperCase() : 'U',
        style: TextStyle(fontSize: 7.5, fontWeight: FontWeight.bold, color: theme.primaryColor),
      ),
    );
  }

  List<Widget> _buildPageNumberWidgets(ThemeData theme) {
    final widgets = <Widget>[];

    final List<int> pagesToShow = [];
    if (_totalPages <= 5) {
      for (int i = 1; i <= _totalPages; i++) {
        pagesToShow.add(i);
      }
    } else {
      pagesToShow.add(1);
      int start = (_currentPage - 1).clamp(2, _totalPages - 1);
      int end = (_currentPage + 1).clamp(2, _totalPages - 1);
      if (_currentPage <= 3) {
        start = 2;
        end = 4;
      } else if (_currentPage >= _totalPages - 2) {
        start = _totalPages - 3;
        end = _totalPages - 1;
      }
      for (int i = start; i <= end; i++) {
        if (!pagesToShow.contains(i)) pagesToShow.add(i);
      }
      if (!pagesToShow.contains(_totalPages)) {
        pagesToShow.add(_totalPages);
      }
    }

    int prevPage = 0;
    for (final page in pagesToShow) {
      if (prevPage != 0 && page > prevPage + 1) {
        widgets.add(
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 2.0),
            child: Text('...', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold, fontSize: 11)),
          ),
        );
      }
      final isCurrent = (page == _currentPage);
      widgets.add(
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 1.5),
          child: SizedBox(
            width: 28,
            height: 28,
            child: isCurrent
                ? ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                      elevation: 0,
                    ),
                    onPressed: () {},
                    child: Text(
                      '$page',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                    ),
                  )
                : TextButton(
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                    ),
                    onPressed: _isLoading ? null : () => _goToPage(page),
                    child: Text(
                      '$page',
                      style: TextStyle(
                        fontSize: 11,
                        color: theme.textTheme.bodyMedium?.color,
                      ),
                    ),
                  ),
          ),
        ),
      );
      prevPage = page;
    }

    return widgets;
  }
}
