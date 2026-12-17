import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/services/supabase_config.dart';

/// Hapus akun sendiri lewat RPC `delete_my_account`
/// (SECURITY DEFINER, migration_36): hanya bisa menghapus diri
/// sendiri (auth.uid()). Workspace milik tunggal ikut terhapus;
/// workspace bersama tetap hidup untuk anggota lain (kepemilikan
/// berpindah ke anggota tertua bila penghapus adalah owner).
/// Sesudah RPC sukses: sesi lokal dibersihkan total.
Future<void> deleteMyAccount() async {
  await SupabaseConfig.client.rpc('delete_my_account');
  try {
    await SupabaseConfig.client.auth.signOut();
  } catch (_) {
    // Akun sudah terhapus di server; sesi lokal tetap dibersihkan.
  }
  final prefs = await SharedPreferences.getInstance();
  await prefs.clear();
}
