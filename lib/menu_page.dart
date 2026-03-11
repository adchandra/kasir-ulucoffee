import 'package:flutter/material.dart';
import 'category_page.dart';
import 'database/database_helper.dart';
import 'utils/currency_helper.dart';

class MenuPage extends StatefulWidget {
  const MenuPage({super.key});

  @override
  State<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState extends State<MenuPage> {
  late Future<List<Map<String, dynamic>>> futureMenus;

  @override
  void initState() {
    super.initState();
    loadMenus();
  }

  void loadMenus() {
    futureMenus = DatabaseHelper.instance.getAllMenus();
  }

  void refreshData() {
    setState(() {
      loadMenus();
    });
  }

  Future<void> deleteMenu(Map<String, dynamic> menu) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Hapus Menu'),
          content: Text(
            'Yakin ingin menghapus menu "${menu['name']}"?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );

    if (confirm == true) {
      await DatabaseHelper.instance.deleteMenu(menu['id'] as int);
      refreshData();
    }
  }

  Future<void> openMenuForm({Map<String, dynamic>? menu}) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MenuFormPage(menu: menu),
      ),
    );

    if (result == true) {
      refreshData();
    }
  }

  Future<void> openCategoryPage() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const CategoryPage(),
      ),
    );
    refreshData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Menu ULU Coffee'),
        actions: [
          IconButton(
            onPressed: openCategoryPage,
            icon: const Icon(Icons.category),
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: futureMenus,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Text('Terjadi error: ${snapshot.error}'),
            );
          }

          final menus = snapshot.data ?? [];

          if (menus.isEmpty) {
            return const Center(
              child: Text('Belum ada data menu'),
            );
          }

          return ListView.builder(
            itemCount: menus.length,
            itemBuilder: (context, index) {
              final item = menus[index];

              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: ListTile(
                  title: Text(item['name'].toString()),
                  subtitle: Text(
                    '${item['category_name']} • ${formatRupiah(item['price'] as int)}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        onPressed: () => openMenuForm(menu: item),
                        icon: const Icon(Icons.edit, color: Colors.orange),
                      ),
                      IconButton(
                        onPressed: () => deleteMenu(item),
                        icon: const Icon(Icons.delete, color: Colors.red),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => openMenuForm(),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class MenuFormPage extends StatefulWidget {
  final Map<String, dynamic>? menu;

  const MenuFormPage({super.key, this.menu});

  @override
  State<MenuFormPage> createState() => _MenuFormPageState();
}

class _MenuFormPageState extends State<MenuFormPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController nameController = TextEditingController();
  final TextEditingController priceController = TextEditingController();

  List<Map<String, dynamic>> categories = [];
  int? selectedCategoryId;

  bool get isEdit => widget.menu != null;

  @override
  void initState() {
    super.initState();

    if (isEdit) {
      nameController.text = widget.menu!['name'].toString();
      priceController.text = widget.menu!['price'].toString();
      selectedCategoryId = widget.menu!['category_id'] as int;
    }

    loadCategories();
  }

  Future<void> loadCategories() async {
    final data = await DatabaseHelper.instance.getAllCategories();

    setState(() {
      categories = data;

      if (!isEdit && data.isNotEmpty) {
        selectedCategoryId = data.first['id'] as int;
      }
    });
  }

  Future<void> saveMenu() async {
    if (!_formKey.currentState!.validate()) return;
    if (selectedCategoryId == null) return;

    if (isEdit) {
      await DatabaseHelper.instance.updateMenu(
        id: widget.menu!['id'] as int,
        name: nameController.text,
        price: int.parse(priceController.text),
        categoryId: selectedCategoryId!,
      );
    } else {
      await DatabaseHelper.instance.insertMenu(
        name: nameController.text,
        price: int.parse(priceController.text),
        categoryId: selectedCategoryId!,
      );
    }

    if (!mounted) return;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Menu' : 'Tambah Menu'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: categories.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : Form(
                key: _formKey,
                child: Column(
                  children: [
                    TextFormField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Nama Menu',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Nama menu wajib diisi';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: priceController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Harga (Rupiah)',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Harga wajib diisi';
                        }
                        if (int.tryParse(value) == null) {
                          return 'Harga harus berupa angka';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<int>(
                      value: selectedCategoryId,
                      decoration: const InputDecoration(
                        labelText: 'Kategori',
                        border: OutlineInputBorder(),
                      ),
                      items: categories.map((category) {
                        return DropdownMenuItem<int>(
                          value: category['id'] as int,
                          child: Text(category['name'].toString()),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() {
                          selectedCategoryId = value;
                        });
                      },
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: saveMenu,
                        child: Text(isEdit ? 'Update Menu' : 'Simpan Menu'),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
