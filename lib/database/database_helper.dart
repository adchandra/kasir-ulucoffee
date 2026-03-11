import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('ulu_coffee.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 3,
      onConfigure: _onConfigure,
      onCreate: _createDB,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE
      )
    ''');

    await db.execute('''
      CREATE TABLE menus (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        price INTEGER NOT NULL,
        category_id INTEGER NOT NULL,
        image TEXT,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        FOREIGN KEY (category_id) REFERENCES categories (id)
      )
    ''');

    await _createOrderTables(db);
    await _seedInitialData(db);
  }

  Future<void> _createOrderTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS orders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_number TEXT NOT NULL UNIQUE,
        total_amount INTEGER NOT NULL,
        total_item INTEGER NOT NULL,
        payment_method TEXT NOT NULL DEFAULT 'CASH',
        amount_paid INTEGER NOT NULL DEFAULT 0,
        change_amount INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS order_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        order_id INTEGER NOT NULL,
        menu_id INTEGER NOT NULL,
        menu_name TEXT NOT NULL,
        price INTEGER NOT NULL,
        qty INTEGER NOT NULL,
        subtotal INTEGER NOT NULL,
        FOREIGN KEY (order_id) REFERENCES orders (id) ON DELETE CASCADE
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createOrderTables(db);
    }

    if (oldVersion < 3) {
      await db.execute(
        "ALTER TABLE orders ADD COLUMN payment_method TEXT NOT NULL DEFAULT 'CASH'",
      );
      await db.execute(
        "ALTER TABLE orders ADD COLUMN amount_paid INTEGER NOT NULL DEFAULT 0",
      );
      await db.execute(
        "ALTER TABLE orders ADD COLUMN change_amount INTEGER NOT NULL DEFAULT 0",
      );
    }
  }

  Future<void> _seedInitialData(Database db) async {
    final categories = [
      'Coffee',
      'Non Coffee',
      'Mojito',
      'Others',
      'Food',
      'Snack',
    ];

    for (final category in categories) {
      await db.insert('categories', {'name': category});
    }

    await db.insert('menus', {
      'name': 'Espresso',
      'price': 18000,
      'category_id': 1,
      'image': '',
      'is_active': 1,
      'created_at': DateTime.now().toIso8601String(),
    });

    await db.insert('menus', {
      'name': 'Cappuccino',
      'price': 25000,
      'category_id': 1,
      'image': '',
      'is_active': 1,
      'created_at': DateTime.now().toIso8601String(),
    });

    await db.insert('menus', {
      'name': 'Cafe Latte',
      'price': 27000,
      'category_id': 1,
      'image': '',
      'is_active': 1,
      'created_at': DateTime.now().toIso8601String(),
    });

    await db.insert('menus', {
      'name': 'Matcha Latte',
      'price': 28000,
      'category_id': 2,
      'image': '',
      'is_active': 1,
      'created_at': DateTime.now().toIso8601String(),
    });

    await db.insert('menus', {
      'name': 'Chocolate',
      'price': 26000,
      'category_id': 2,
      'image': '',
      'is_active': 1,
      'created_at': DateTime.now().toIso8601String(),
    });

    await db.insert('menus', {
      'name': 'Lemon Mojito',
      'price': 22000,
      'category_id': 3,
      'image': '',
      'is_active': 1,
      'created_at': DateTime.now().toIso8601String(),
    });

    await db.insert('menus', {
      'name': 'French Fries',
      'price': 20000,
      'category_id': 6,
      'image': '',
      'is_active': 1,
      'created_at': DateTime.now().toIso8601String(),
    });

    await db.insert('menus', {
      'name': 'Rice Bowl',
      'price': 30000,
      'category_id': 5,
      'image': '',
      'is_active': 1,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, dynamic>>> getAllCategories() async {
    final db = await instance.database;
    return await db.query('categories', orderBy: 'id ASC');
  }

  Future<List<Map<String, dynamic>>> getAllMenus() async {
    final db = await instance.database;
    return await db.rawQuery('''
      SELECT 
        menus.id,
        menus.name,
        menus.price,
        menus.image,
        menus.is_active,
        menus.category_id,
        categories.name AS category_name
      FROM menus
      JOIN categories ON menus.category_id = categories.id
      ORDER BY menus.id DESC
    ''');
  }

  Future<List<Map<String, dynamic>>> getActiveMenus() async {
    final db = await instance.database;
    return await db.rawQuery('''
      SELECT 
        menus.id,
        menus.name,
        menus.price,
        menus.image,
        menus.is_active,
        menus.category_id,
        categories.name AS category_name
      FROM menus
      JOIN categories ON menus.category_id = categories.id
      WHERE menus.is_active = 1
      ORDER BY categories.name ASC, menus.name ASC
    ''');
  }

  Future<int> insertCategory(String name) async {
    final db = await instance.database;
    return await db.insert('categories', {'name': name.trim()});
  }

  Future<int> updateCategory(int id, String name) async {
    final db = await instance.database;
    return await db.update(
      'categories',
      {'name': name.trim()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> countMenusByCategory(int categoryId) async {
    final db = await instance.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM menus WHERE category_id = ?',
      [categoryId],
    );
    return (result.first['total'] as num).toInt();
  }

  Future<int> deleteCategory(int id) async {
    final db = await instance.database;
    return await db.delete(
      'categories',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> insertMenu({
    required String name,
    required int price,
    required int categoryId,
    String image = '',
  }) async {
    final db = await instance.database;
    return await db.insert('menus', {
      'name': name.trim(),
      'price': price,
      'category_id': categoryId,
      'image': image,
      'is_active': 1,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<int> updateMenu({
    required int id,
    required String name,
    required int price,
    required int categoryId,
    String image = '',
    int isActive = 1,
  }) async {
    final db = await instance.database;
    return await db.update(
      'menus',
      {
        'name': name.trim(),
        'price': price,
        'category_id': categoryId,
        'image': image,
        'is_active': isActive,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteMenu(int id) async {
    final db = await instance.database;
    return await db.delete(
      'menus',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> createOrder({
    required String invoiceNumber,
    required int totalAmount,
    required int totalItem,
    required String paymentMethod,
    required int amountPaid,
    required int changeAmount,
    required List<Map<String, dynamic>> items,
  }) async {
    final db = await instance.database;

    return await db.transaction((txn) async {
      final orderId = await txn.insert('orders', {
        'invoice_number': invoiceNumber,
        'total_amount': totalAmount,
        'total_item': totalItem,
        'payment_method': paymentMethod,
        'amount_paid': amountPaid,
        'change_amount': changeAmount,
        'created_at': DateTime.now().toIso8601String(),
      });

      for (final item in items) {
        await txn.insert('order_items', {
          'order_id': orderId,
          'menu_id': item['menu_id'],
          'menu_name': item['menu_name'],
          'price': item['price'],
          'qty': item['qty'],
          'subtotal': item['subtotal'],
        });
      }

      return orderId;
    });
  }

  Future<List<Map<String, dynamic>>> getAllOrders() async {
    final db = await instance.database;
    return await db.query(
      'orders',
      orderBy: 'id DESC',
    );
  }

  Future<List<Map<String, dynamic>>> getOrderItemsByOrderId(int orderId) async {
    final db = await instance.database;
    return await db.query(
      'order_items',
      where: 'order_id = ?',
      whereArgs: [orderId],
      orderBy: 'id ASC',
    );
  }
}
