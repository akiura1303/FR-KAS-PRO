import 'dart:io';
import 'dart:typed_data';
import 'package:csv/csv.dart';
import 'package:excel/excel.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:sqflite/sqflite.dart';

const teal = Color(0xFF087F78);
const ink = Color(0xFF1E293B);
final money = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
final dates = DateFormat('dd MMM yyyy', 'id_ID');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await FinanceDb.instance.database;
  runApp(const FrKasApp());
}

class FrKasApp extends StatelessWidget {
  const FrKasApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'FR KAS PRO',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, colorScheme: ColorScheme.fromSeed(seedColor: teal, brightness: Brightness.light), scaffoldBackgroundColor: const Color(0xFFF3F7F8), appBarTheme: const AppBarTheme(backgroundColor: teal, foregroundColor: Colors.white), cardTheme: CardThemeData(color: Colors.white, elevation: 2, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)))),
    home: const HomePage(),
  );
}

class Tx {
  final int? id;
  final String type, category, wallet, note, date;
  final int amount;
  Tx({this.id, required this.type, required this.category, required this.wallet, required this.note, required this.date, required this.amount});
  Map<String,Object?> toMap() => {'id':id,'type':type,'category':category,'wallet':wallet,'note':note,'date':date,'amount':amount};
  factory Tx.fromMap(Map<String,Object?> m) => Tx(id:m['id'] as int, type:m['type'] as String, category:m['category'] as String, wallet:m['wallet'] as String, note:m['note'] as String, date:m['date'] as String, amount:m['amount'] as int);
}

class FinanceDb {
  FinanceDb._();
  static final instance = FinanceDb._();
  Database? _db;
  Future<Database> get database async {
    if (_db != null) return _db!;
    final root = await getDatabasesPath();
    _db = await openDatabase(p.join(root,'fr_kas_pro.db'), version:1, onCreate:(db,_) async {
      await db.execute('CREATE TABLE transactions(id INTEGER PRIMARY KEY AUTOINCREMENT, type TEXT NOT NULL, category TEXT NOT NULL, wallet TEXT NOT NULL, note TEXT NOT NULL, date TEXT NOT NULL, amount INTEGER NOT NULL)');
    });
    return _db!;
  }
  Future<List<Tx>> all() async { final result = await (await database).query('transactions', orderBy:'date DESC, id DESC'); return result.map(Tx.fromMap).toList(); }
  Future<void> save(Tx tx) async { final db=await database; if(tx.id==null){await db.insert('transactions',tx.toMap()..remove('id'));}else{await db.update('transactions',tx.toMap()..remove('id'),where:'id=?',whereArgs:[tx.id]);} }
  Future<void> delete(int id) async { await (await database).delete('transactions',where:'id=?',whereArgs:[id]); }
}

class HomePage extends StatefulWidget { const HomePage({super.key}); @override State<HomePage> createState()=>_HomePageState(); }
class _HomePageState extends State<HomePage> {
  int tab=0; List<Tx> rows=[]; bool loading=true;
  DateTime? filterStart, filterEnd;
  DateTime get monthStart => DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime get monthEnd => DateTime(DateTime.now().year, DateTime.now().month + 1, 0);
  List<Tx> get filteredRows => rows.where((t) { final d=DateTime.parse(t.date); final start=filterStart==null?null:DateTime(filterStart!.year,filterStart!.month,filterStart!.day); final end=filterEnd==null?null:DateTime(filterEnd!.year,filterEnd!.month,filterEnd!.day); return (start==null||!d.isBefore(start))&&(end==null||!d.isAfter(end)); }).toList();
  int get periodIncome=>filteredRows.where((e)=>e.type=='Pemasukan').fold(0,(a,b)=>a+b.amount);
  int get periodExpense=>filteredRows.where((e)=>e.type=='Pengeluaran').fold(0,(a,b)=>a+b.amount);
  int get periodBalance=>periodIncome-periodExpense;
  void setThisMonth(){setState((){filterStart=monthStart;filterEnd=monthEnd;});}
  void setLastMonth(){final now=DateTime.now();final first=DateTime(now.year,now.month-1,1);setState((){filterStart=first;filterEnd=DateTime(now.year,now.month,0);});}
  void setAllDates(){setState((){filterStart=null;filterEnd=null;});}
  Future<void> chooseStart() async {final d=await showDatePicker(context:context,initialDate:filterStart??DateTime.now(),firstDate:DateTime(2000),lastDate:DateTime(2100));if(d!=null)setState((){filterStart=d;if(filterEnd!=null&&filterEnd!.isBefore(d))filterEnd=d;});}
  Future<void> chooseEnd() async {final d=await showDatePicker(context:context,initialDate:filterEnd??DateTime.now(),firstDate:DateTime(2000),lastDate:DateTime(2100));if(d!=null)setState((){filterEnd=d;if(filterStart!=null&&filterStart!.isAfter(d))filterStart=d;});}
  String get periodLabel => filterStart==null&&filterEnd==null?'Semua tanggal':'${filterStart==null?'Awal':dates.format(filterStart!)} – ${filterEnd==null?'Sekarang':dates.format(filterEnd!)}';
  @override void initState(){super.initState(); filterStart=monthStart; filterEnd=monthEnd; refresh();}
  Future<void> refresh() async { final data=await FinanceDb.instance.all(); if(mounted)setState(() { rows=data; loading=false; }); }
  int get income=>rows.where((e)=>e.type=='Pemasukan').fold(0,(a,b)=>a+b.amount);
  int get expense=>rows.where((e)=>e.type=='Pengeluaran').fold(0,(a,b)=>a+b.amount);
  int get balance=>income-expense;
  Future<void> add({Tx? tx}) async { await Navigator.push(context,MaterialPageRoute(builder:(_)=>TransactionPage(tx:tx))); await refresh(); }
  Future<void> exportCsv() async {
    final data=<List<dynamic>>[['ID','Tanggal','Jenis','Kategori','Dompet','Nominal','Catatan'],...filteredRows.map((t)=>[t.id,t.date,t.type,t.category,t.wallet,t.amount,t.note])];
    final csv=const ListToCsvConverter().convert(data);
    await shareFile('FR-KAS-Laporan.csv',Uint8List.fromList([0xEF,0xBB,0xBF,...csv.codeUnits]));
  }
  Future<void> exportExcel() async {
    final book=Excel.createExcel(); final sheet=book['Transaksi'];
    sheet.appendRow(['ID','Tanggal','Jenis','Kategori','Dompet','Nominal','Catatan'].map((e)=>TextCellValue(e)).toList());
    for(final t in filteredRows){sheet.appendRow([IntCellValue(t.id??0),TextCellValue(t.date),TextCellValue(t.type),TextCellValue(t.category),TextCellValue(t.wallet),IntCellValue(t.amount),TextCellValue(t.note)]);}
    final bytes=book.encode(); if(bytes!=null) await shareFile('FR-KAS-Laporan.xlsx',Uint8List.fromList(bytes));
  }
  Future<void> exportPdf() async {
    final doc=pw.Document();
    doc.addPage(pw.MultiPage(build:(_)=>[
      pw.Header(level:0,child:pw.Text('FR KAS PRO - LAPORAN KEUANGAN')),
      pw.Text('Periode: $periodLabel'),
      pw.Text('Saldo bersih periode: ${money.format(periodBalance)}'),
      pw.Text('Total pemasukan: ${money.format(periodIncome)}    Total pengeluaran: ${money.format(periodExpense)}'),
      pw.SizedBox(height:16),
      pw.TableHelper.fromTextArray(headers:['Tanggal','Jenis','Kategori','Dompet','Nominal','Catatan'],data:filteredRows.map((t)=>[t.date,t.type,t.category,t.wallet,money.format(t.amount),t.note]).toList()),
    ]));
    await shareFile('FR-KAS-Laporan.pdf',Uint8List.fromList(await doc.save()));
  }
  Future<void> shareFile(String name,Uint8List bytes) async { final dir=await getTemporaryDirectory(); final file=File(p.join(dir.path,name)); await file.writeAsBytes(bytes,flush:true); await Share.shareXFiles([XFile(file.path)],text:'Laporan FR KAS PRO'); }
  @override Widget build(BuildContext context){
    final pages=[dashboard(),transactions(),reports(),settings()];
    return Scaffold(appBar:AppBar(title:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('FR KAS PRO',style:TextStyle(fontWeight:FontWeight.w900,letterSpacing:1)),Text('Kelola uang dengan lebih teratur',style:TextStyle(fontSize:12,fontWeight:FontWeight.w400))]),toolbarHeight:76),
      body:loading?const Center(child:CircularProgressIndicator()):pages[tab],
      floatingActionButton:tab==0||tab==1?FloatingActionButton.extended(onPressed:()=>add(),backgroundColor:teal,foregroundColor:Colors.white,icon:const Icon(Icons.add),label:const Text('Transaksi')):null,
      bottomNavigationBar:NavigationBar(selectedIndex:tab,onDestinationSelected:(v)=>setState(()=>tab=v),destinations:const [NavigationDestination(icon:Icon(Icons.dashboard_rounded),label:'Beranda'),NavigationDestination(icon:Icon(Icons.receipt_long),label:'Transaksi'),NavigationDestination(icon:Icon(Icons.analytics),label:'Laporan'),NavigationDestination(icon:Icon(Icons.settings),label:'Pengaturan')]));
  }
  Widget dashboard()=>RefreshIndicator(onRefresh:refresh,child:ListView(padding:const EdgeInsets.all(16),children:[
    Container(padding:const EdgeInsets.all(22),decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFF075E59),Color(0xFF13A394)]),borderRadius:BorderRadius.circular(26)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('TOTAL SALDO',style:TextStyle(color:Colors.white70,fontWeight:FontWeight.w600)),const SizedBox(height:8),Text(money.format(balance),style:const TextStyle(color:Colors.white,fontSize:30,fontWeight:FontWeight.w900)),const SizedBox(height:20),Row(children:[Expanded(child:stat('Pemasukan',income,Icons.south_west)),Expanded(child:stat('Pengeluaran',expense,Icons.north_east))])]),
    ),
    const SizedBox(height:22),const Text('Menu utama',style:TextStyle(fontSize:21,fontWeight:FontWeight.w900,color:ink)),const SizedBox(height:12),
    GridView.count(crossAxisCount:2,shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),crossAxisSpacing:12,mainAxisSpacing:12,childAspectRatio:1.25,children:[
      menu('Pemasukan',Icons.add_circle, const Color(0xFF18A889),()=>add()),
      menu('Pengeluaran',Icons.remove_circle, const Color(0xFF9565D5),()=>add()),
      menu('Transaksi',Icons.swap_horiz, const Color(0xFFEA9A3C),()=>setState(()=>tab=1)),
      menu('Laporan',Icons.insert_chart, const Color(0xFF299CB1),()=>setState(()=>tab=2)),
    ]),
    const SizedBox(height:22),sectionTitle('Transaksi terbaru',()=>setState(()=>tab=1)),
    if(rows.isEmpty) const Padding(padding:EdgeInsets.all(24),child:Center(child:Text('Belum ada transaksi. Tekan tombol Transaksi untuk mulai.')))
    else ...rows.take(5).map(txTile),
  ]));
  Widget stat(String title,int amount,IconData icon)=>Row(children:[Icon(icon,color:Colors.white,size:18),const SizedBox(width:7),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:const TextStyle(color:Colors.white70,fontSize:12)),Text(money.format(amount),style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold,fontSize:14))]))]);
  Widget menu(String title,IconData icon,Color color,VoidCallback tap)=>InkWell(onTap:tap,borderRadius:BorderRadius.circular(22),child:Container(decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(22),boxShadow:[BoxShadow(color:Colors.black.withOpacity(.06),blurRadius:14,offset:const Offset(0,5))]),padding:const EdgeInsets.all(14),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Container(width:62,height:62,decoration:BoxDecoration(color:color,borderRadius:BorderRadius.circular(20)),child:Icon(icon,color:Colors.white,size:32)),const SizedBox(height:10),Text(title,style:const TextStyle(fontWeight:FontWeight.w800,fontSize:16))])));
  Widget sectionTitle(String title,VoidCallback tap)=>Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text(title,style:const TextStyle(fontSize:18,fontWeight:FontWeight.w900)),TextButton(onPressed:tap,child:const Text('Lihat semua'))]);
  Widget txTile(Tx t)=>Card(child:ListTile(onTap:()=>add(tx:t),leading:CircleAvatar(backgroundColor:t.type=='Pemasukan'?const Color(0xFFE0F5ED):const Color(0xFFFCE8E8),child:Icon(t.type=='Pemasukan'?Icons.south_west:Icons.north_east,color:t.type=='Pemasukan'?teal:Colors.red)),title:Text(t.category,style:const TextStyle(fontWeight:FontWeight.bold)),subtitle:Text('${dates.format(DateTime.parse(t.date))} • ${t.wallet}${t.note.isEmpty?'':' • '+t.note}',maxLines:1,overflow:TextOverflow.ellipsis),trailing:Text('${t.type=='Pemasukan'?'+':'−'}${money.format(t.amount)}',style:TextStyle(fontWeight:FontWeight.w800,color:t.type=='Pemasukan'?teal:Colors.red))));
  Widget periodFilter()=>Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    const Text('Filter periode',style:TextStyle(fontWeight:FontWeight.w900,fontSize:16)),
    const SizedBox(height:10),
    Wrap(spacing:8,runSpacing:8,children:[
      ActionChip(label:const Text('Bulan ini'),onPressed:setThisMonth),
      ActionChip(label:const Text('Bulan lalu'),onPressed:setLastMonth),
      ActionChip(label:const Text('Semua'),onPressed:setAllDates),
    ]),
    const SizedBox(height:10),
    Row(children:[
      Expanded(child:OutlinedButton.icon(onPressed:chooseStart,icon:const Icon(Icons.calendar_today,size:16),label:Text(filterStart==null?'Dari tanggal':DateFormat('dd/MM/yy').format(filterStart!)))),
      const Padding(padding:EdgeInsets.symmetric(horizontal:6),child:Text('–')),
      Expanded(child:OutlinedButton.icon(onPressed:chooseEnd,icon:const Icon(Icons.event,size:16),label:Text(filterEnd==null?'Sampai tanggal':DateFormat('dd/MM/yy').format(filterEnd!)))),
    ]),
    const SizedBox(height:6),Text(periodLabel,style:const TextStyle(color:Colors.blueGrey,fontSize:12)),
  ])));
  Widget periodSummary()=>Row(children:[
    Expanded(child:reportCard('Uang masuk',periodIncome,teal,Icons.south_west)),
    const SizedBox(width:8),
    Expanded(child:reportCard('Uang keluar',periodExpense,Colors.red,Icons.north_east)),
  ]);
  Widget transactions()=>ListView(padding:const EdgeInsets.all(14),children:[
    sectionTitle('Transaksi',refresh),periodFilter(),
    Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Text('Ringkasan • ${filteredRows.length} transaksi',style:const TextStyle(fontWeight:FontWeight.w800))),
    periodSummary(),
    if(filteredRows.isEmpty)const Padding(padding:EdgeInsets.all(30),child:Center(child:Text('Tidak ada transaksi pada periode ini'))) else ...filteredRows.map((t)=>txTile(t))
  ]);
  Widget reports()=>ListView(padding:const EdgeInsets.all(16),children:[
    const Text('Analitik keuangan',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),
    const SizedBox(height:10),periodFilter(),
    const SizedBox(height:8),reportCard('Total uang masuk',periodIncome,teal,Icons.trending_up),
    reportCard('Total uang keluar',periodExpense,Colors.red,Icons.trending_down),
    reportCard('Saldo bersih periode',periodBalance,ink,Icons.account_balance_wallet),
    Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Text('${filteredRows.length} transaksi • ${periodLabel}',style:const TextStyle(color:Colors.blueGrey))),
    const SizedBox(height:8),const Text('Ekspor laporan',style:TextStyle(fontSize:18,fontWeight:FontWeight.w900)),
    const SizedBox(height:8),exportButton('Excel (.xlsx)',Icons.table_chart,exportExcel),exportButton('CSV',Icons.description,exportCsv),exportButton('PDF',Icons.picture_as_pdf,exportPdf),
    const Padding(padding:EdgeInsets.only(top:12),child:Text('Ringkasan dan daftar transaksi mengikuti filter periode yang dipilih.',style:TextStyle(color:Colors.blueGrey))),
  ]);
  Widget reportCard(String title,int amount,Color color,IconData icon)=>Card(child:ListTile(leading:CircleAvatar(backgroundColor:color.withOpacity(.12),child:Icon(icon,color:color)),title:Text(title),subtitle:Text(money.format(amount),style:TextStyle(fontWeight:FontWeight.w900,fontSize:20,color:color))));
  Widget exportButton(String title,IconData icon,VoidCallback run)=>Card(child:ListTile(leading:Icon(icon,color:teal),title:Text('Export $title'),trailing:const Icon(Icons.share),onTap:run));
  Widget settings()=>ListView(padding:const EdgeInsets.all(16),children:[const Text('Pengaturan',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),const SizedBox(height:12),const Card(child:ListTile(leading:Icon(Icons.storage,color:teal),title:Text('Penyimpanan lokal'),subtitle:Text('Database SQLite di perangkat. Data tidak memerlukan internet.'))),Card(child:ListTile(leading:const Icon(Icons.backup,color:teal),title:const Text('Ekspor / backup data'),subtitle:const Text('Gunakan ekspor Excel atau CSV pada menu Laporan.'),onTap:()=>setState(()=>tab=2))),const Card(child:ListTile(leading:Icon(Icons.info_outline,color:teal),title:Text('FR KAS PRO'),subtitle:Text('Versi 1.0.0 • Offline Finance Manager')))]);
}

class TransactionPage extends StatefulWidget { final Tx? tx; const TransactionPage({super.key,this.tx}); @override State<TransactionPage> createState()=>_TransactionPageState(); }
class _TransactionPageState extends State<TransactionPage>{
  final form=GlobalKey<FormState>(); late String type,category,wallet,date,note; late TextEditingController amount;
  final categories=['Gaji','Bonus','Usaha','Hadiah','Makan','Transportasi','Belanja','Tagihan','Kesehatan','Pendidikan','Hiburan','Lainnya'];
  final wallets=['Tunai','Bank','E-wallet','Tabungan'];
  @override void initState(){super.initState();final t=widget.tx;type=t?.type??'Pemasukan';category=t?.category??'Gaji';wallet=t?.wallet??'Tunai';date=t?.date??DateTime.now().toIso8601String().substring(0,10);note=t?.note??'';amount=TextEditingController(text:t==null?'':t.amount.toString());}
  @override void dispose(){amount.dispose();super.dispose();}
  Future<void> save() async {if(!form.currentState!.validate())return;final tx=Tx(id:widget.tx?.id,type:type,category:category,wallet:wallet,date:date,note:note,amount:int.parse(amount.text));await FinanceDb.instance.save(tx);if(mounted)Navigator.pop(context);}
  Future<void> remove() async {if(widget.tx?.id==null)return;await FinanceDb.instance.delete(widget.tx!.id!);if(mounted)Navigator.pop(context);}
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(widget.tx==null?'Tambah transaksi':'Edit transaksi'),actions:[if(widget.tx!=null)IconButton(onPressed:remove,icon:const Icon(Icons.delete_outline))]),body:Form(key:form,child:ListView(padding:const EdgeInsets.all(18),children:[
    SegmentedButton<String>(segments:const [ButtonSegment(value:'Pemasukan',label:Text('Masuk'),icon:Icon(Icons.south_west)),ButtonSegment(value:'Pengeluaran',label:Text('Keluar'),icon:Icon(Icons.north_east))],selected:{type},onSelectionChanged:(v)=>setState(()=>type=v.first)),
    const SizedBox(height:18),const Text('Nominal (Rupiah)',style:TextStyle(fontWeight:FontWeight.bold)),const SizedBox(height:7),TextFormField(controller:amount,keyboardType:TextInputType.number,decoration:const InputDecoration(prefixText:'Rp ',hintText:'0',filled:true,border:OutlineInputBorder(borderRadius:BorderRadius.all(Radius.circular(14)))),validator:(v)=>v==null||int.tryParse(v)==null||int.parse(v)<=0?'Masukkan nominal yang valid':null),
    const SizedBox(height:16),DropdownButtonFormField<String>(value:category,decoration:const InputDecoration(labelText:'Kategori',border:OutlineInputBorder()),items:categories.map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setState(()=>category=v!)),
    const SizedBox(height:14),DropdownButtonFormField<String>(value:wallet,decoration:const InputDecoration(labelText:'Dompet / sumber dana',border:OutlineInputBorder()),items:wallets.map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setState(()=>wallet=v!)),
    const SizedBox(height:14),TextFormField(initialValue:date,readOnly:true,decoration:const InputDecoration(labelText:'Tanggal transaksi',prefixIcon:Icon(Icons.calendar_month),border:OutlineInputBorder()),onTap:()async{final d=await showDatePicker(context:context,initialDate:DateTime.parse(date),firstDate:DateTime(2000),lastDate:DateTime(2100));if(d!=null)setState(()=>date=d.toIso8601String().substring(0,10));}),
    const SizedBox(height:14),TextFormField(initialValue:note,maxLines:3,decoration:const InputDecoration(labelText:'Catatan / keterangan',hintText:'Contoh: gaji bulan November, makan siang...',border:OutlineInputBorder()),onChanged:(v)=>note=v),
    const SizedBox(height:24),FilledButton.icon(onPressed:save,icon:const Icon(Icons.save),label:const Padding(padding:EdgeInsets.all(13),child:Text('Simpan transaksi'))),
    if(widget.tx!=null)TextButton.icon(onPressed:remove,icon:const Icon(Icons.delete,color:Colors.red),label:const Text('Hapus transaksi',style:TextStyle(color:Colors.red))),
  ])));
}
