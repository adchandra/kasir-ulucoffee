import 'package:flutter/material.dart';

import 'database/database_helper.dart';

class UsersPage extends StatefulWidget {
  const UsersPage({super.key});

  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  late Future<List<Map<String, dynamic>>> futureCashiers;

  @override
  void initState() {
    super.initState();
    loadCashiers();
  }

  void loadCashiers() {
    futureCashiers = DatabaseHelper.instance.getCashierUsers();
  }

  void refreshCashiers() {
    setState(() {
      loadCashiers();
    });
  }

  Future<void> showCashierForm({Map<String, dynamic>? user}) async {
    final isEdit = user != null;

    final fullNameController = TextEditingController(
      text: isEdit ? user['full_name'].toString() : '',
    );
    final usernameController = TextEditingController(
      text: isEdit ? user['username'].toString() : '',
    );
    final pinController = TextEditingController();

    final resultMessage = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        bool obscurePin = true;
        bool isSubmitting = false;
        String? errorText;

        return StatefulBuilder(
          builder: (context, setStateDialog) {
            Future<void> submit() async {
              FocusScope.of(dialogContext).unfocus();

              final fullName = fullNameController.text.trim();
              final username = usernameController.text.trim().toLowerCase();
              final pin = pinController.text.trim();

              if (fullName.isEmpty) {
                setStateDialog(() {
                  errorText = 'Nama lengkap wajib diisi';
                });
                return;
              }

              if (username.isEmpty) {
                setStateDialog(() {
                  errorText = 'Username wajib diisi';
                });
                return;
              }

              if (!isEdit && pin.isEmpty) {
                setStateDialog(() {
                  errorText = 'PIN wajib diisi untuk akun baru';
                });
                return;
              }

              if (pin.isNotEmpty && pin.length < 4) {
                setStateDialog(() {
                  errorText = 'PIN minimal 4 digit';
                });
                return;
              }

              setStateDialog(() {
                isSubmitting = true;
                errorText = null;
              });

              try {
                final isUsernameTaken =
                    await DatabaseHelper.instance.isUsernameTaken(
                  username,
                  exceptUserId: isEdit ? (user['id'] as num).toInt() : null,
                );

                if (!dialogContext.mounted) return;

                if (isUsernameTaken) {
                  setStateDialog(() {
                    isSubmitting = false;
                    errorText = 'Username sudah digunakan';
                  });
                  return;
                }

                if (isEdit) {
                  await DatabaseHelper.instance.updateUser(
                    userId: (user['id'] as num).toInt(),
                    fullName: fullName,
                    username: username,
                    pin: pin.isEmpty ? null : pin,
                  );
                } else {
                  await DatabaseHelper.instance.createUser(
                    fullName: fullName,
                    username: username,
                    pin: pin,
                    role: 'cashier',
                  );
                }

                if (!dialogContext.mounted) return;

                Navigator.of(dialogContext).pop(
                  isEdit
                      ? 'Akun kasir berhasil diperbarui'
                      : 'Akun kasir berhasil dibuat',
                );
              } catch (e) {
                if (!dialogContext.mounted) return;

                setStateDialog(() {
                  isSubmitting = false;
                  errorText = 'Gagal menyimpan akun: $e';
                });
              }
            }

            return AlertDialog(
              title: Text(isEdit ? 'Edit Akun Kasir' : 'Tambah Akun Kasir'),
              content: SingleChildScrollView(
                child: SizedBox(
                  width: 420,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: fullNameController,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Nama Lengkap',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: usernameController,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Username',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: pinController,
                        obscureText: obscurePin,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: isEdit
                              ? 'PIN Baru (kosongkan jika tidak diubah)'
                              : 'PIN',
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            onPressed: isSubmitting
                                ? null
                                : () {
                                    setStateDialog(() {
                                      obscurePin = !obscurePin;
                                    });
                                  },
                            icon: Icon(
                              obscurePin
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                            ),
                          ),
                        ),
                        onFieldSubmitted: (_) {
                          if (!isSubmitting) {
                            submit();
                          }
                        },
                      ),
                      if (errorText != null) ...[
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            errorText!,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting
                      ? null
                      : () => Navigator.of(dialogContext).pop(),
                  child: const Text('Batal'),
                ),
                ElevatedButton(
                  onPressed: isSubmitting ? null : submit,
                  child: isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(isEdit ? 'Simpan' : 'Buat Akun'),
                ),
              ],
            );
          },
        );
      },
    );

    fullNameController.dispose();
    usernameController.dispose();
    pinController.dispose();

    if (!mounted || resultMessage == null) return;

    refreshCashiers();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(resultMessage)),
    );
  }

  Future<void> toggleUserStatus(Map<String, dynamic> user) async {
    final isActive = (user['is_active'] as num).toInt() == 1;
    final nextStatus = !isActive;

    final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) {
            return AlertDialog(
              title: Text(nextStatus ? 'Aktifkan Akun' : 'Nonaktifkan Akun'),
              content: Text(
                nextStatus
                    ? 'Aktifkan akun ${user['full_name']}?'
                    : 'Nonaktifkan akun ${user['full_name']}?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Batal'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Ya'),
                ),
              ],
            );
          },
        ) ??
        false;

    if (!confirmed) return;

    await DatabaseHelper.instance.updateUserStatus(
      userId: (user['id'] as num).toInt(),
      isActive: nextStatus,
    );

    refreshCashiers();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          nextStatus ? 'Akun kasir diaktifkan' : 'Akun kasir dinonaktifkan',
        ),
      ),
    );
  }

  Widget buildUserCard(Map<String, dynamic> user) {
    final isActive = (user['is_active'] as num).toInt() == 1;
    final fullName = user['full_name'].toString();
    final username = user['username'].toString();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  child: Text(
                    fullName.isNotEmpty ? fullName[0].toUpperCase() : 'K',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        fullName,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text('Username: $username'),
                    ],
                  ),
                ),
                Chip(
                  label: Text(isActive ? 'Aktif' : 'Nonaktif'),
                  backgroundColor:
                      isActive ? Colors.green.shade100 : Colors.red.shade100,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => showCashierForm(user: user),
                    icon: const Icon(Icons.edit),
                    label: const Text('Edit'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => toggleUserStatus(user),
                    icon: Icon(
                      isActive ? Icons.block : Icons.check_circle,
                    ),
                    label: Text(isActive ? 'Nonaktifkan' : 'Aktifkan'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget buildContent(List<Map<String, dynamic>> users) {
    if (users.isEmpty) {
      return const Center(
        child: Text('Belum ada akun kasir'),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: users.length,
      itemBuilder: (context, index) {
        return buildUserCard(users[index]);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manajemen Akun Kasir'),
        actions: [
          IconButton(
            onPressed: refreshCashiers,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: futureCashiers,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Text('Terjadi error: ${snapshot.error}'),
            );
          }

          final users = snapshot.data ?? [];
          return buildContent(users);
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showCashierForm(),
        icon: const Icon(Icons.person_add),
        label: const Text('Tambah Kasir'),
      ),
    );
  }
}
