import 'package:supabase_flutter/supabase_flutter.dart';

void main() async {
  await Supabase.initialize(
    url: 'https://ynqgntatgwwntaosckob.supabase.co',
    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InlucWdudGF0Z3d3bnRhb3Nja29iIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODEzOTMxMDEsImV4cCI6MjA5Njk2OTEwMX0.7BbkjonvnX_n6QumuRz_6LRZxKIKt42RtLZ13ouHA4U',
  );
  
  final supabase = Supabase.instance.client;
  final res = await supabase.from('users').select().limit(1);
  print(res);
}