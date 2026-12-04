import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import '../../models/item.dart';
import '../../services/item_service.dart';
import '../../widgets/item_card.dart';

class WatchlistScreen extends StatefulWidget {
  const WatchlistScreen({super.key});

  @override
  State<WatchlistScreen> createState() => _WatchlistScreenState();
}

class _WatchlistScreenState extends State<WatchlistScreen> {
  List<Item> _items = [];
  int _maxLimit = 10;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadWatchlist();
  }

  Future<void> _loadWatchlist() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await ItemService.getWatchlistData();
      if (!mounted) return;
      setState(() {
        _items = data['items'] as List<Item>;
        _maxLimit = data['limit'] as int;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${context.tr('dashboard.watchlist_title')} ${_items.length}/$_maxLimit',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: _buildContent(),
    );
  }

  Widget _buildContent() {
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
              const Icon(Icons.error_outline, size: 48, color: Colors.redAccent),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                icon: const Icon(Icons.refresh),
                label: Text(context.tr('common.refresh')),
                onPressed: _loadWatchlist,
              ),
            ],
          ),
        ),
      );
    }

    if (_items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadWatchlist,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 600 ? 3 : (constraints.maxWidth > 380 ? 2 : 1);
        final cardAspectRatio = crossAxisCount == 1 ? 0.86 : 0.63;
        return RefreshIndicator(
          onRefresh: _loadWatchlist,
          child: GridView.builder(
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
                onRefresh: _loadWatchlist,
              );
            },
          ),
        );
      },
    );
  }
}
