import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:home_widget/home_widget.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

final notifications = FlutterLocalNotificationsPlugin();

class CalendarOccasion {
  final int month, day;
  final String title;
  final bool holiday;
  const CalendarOccasion(this.month, this.day, this.title, {this.holiday=false});
}

// مناسبت‌های ثابت بر اساس ماه و روز شمسی. مناسبت‌های قمریِ متغیر باید از تقویم رسمی هر سال دریافت شوند.
const calendarOccasions = <CalendarOccasion>[
  CalendarOccasion(1, 1, 'آغاز نوروز', holiday:true),
  CalendarOccasion(1, 2, 'عید نوروز', holiday:true),
  CalendarOccasion(1, 3, 'عید نوروز', holiday:true),
  CalendarOccasion(1, 4, 'عید نوروز', holiday:true),
  CalendarOccasion(1, 12, 'روز جمهوری اسلامی ایران', holiday:true),
  CalendarOccasion(1, 13, 'روز طبیعت', holiday:true),
  CalendarOccasion(2, 1, 'روز بزرگداشت سعدی'),
  CalendarOccasion(2, 10, 'روز ملی خلیج فارس'),
  CalendarOccasion(2, 25, 'روز بزرگداشت فردوسی'),
  CalendarOccasion(3, 14, 'رحلت امام خمینی', holiday:true),
  CalendarOccasion(3, 15, 'قیام ۱۵ خرداد', holiday:true),
  CalendarOccasion(5, 25, 'روز بزرگداشت حکیم عمر خیام'),
  CalendarOccasion(6, 31, 'آغاز هفته دفاع مقدس'),
  CalendarOccasion(8, 13, 'روز دانش‌آموز'),
  CalendarOccasion(9, 16, 'روز دانشجو'),
  CalendarOccasion(10, 5, 'روز ایمنی در برابر زلزله'),
  CalendarOccasion(11, 22, 'پیروزی انقلاب اسلامی', holiday:true),
  CalendarOccasion(12, 5, 'روز مهندسی'),
  CalendarOccasion(12, 29, 'روز ملی شدن صنعت نفت ایران', holiday:true),
];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tz.initializeTimeZones();
  const android = AndroidInitializationSettings('@mipmap/ic_launcher');
  await notifications.initialize(const InitializationSettings(android: android));
  runApp(const RooznegarApp());
}

class RooznegarApp extends StatefulWidget {
  const RooznegarApp({super.key});
  @override
  State<RooznegarApp> createState() => _RooznegarAppState();
}

class _RooznegarAppState extends State<RooznegarApp> {
  ThemeMode mode = ThemeMode.system;
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'تقویم',
    locale: const Locale('fa'),
    supportedLocales: const [Locale('fa'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    themeMode: mode,
    theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff2878d0)), useMaterial3: true, fontFamily: 'sans-serif'),
    darkTheme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff62a8ff), brightness: Brightness.dark), useMaterial3: true, fontFamily: 'sans-serif'),
    home: PlannerHome(onTheme: (v) => setState(() => mode = v)),
  );
}

class PlannerTask {
  String id, title, note, date, time, repeat;
  bool done, reminder;
  int reminderMinutes;
  PlannerTask({required this.id, required this.title, required this.note, required this.date, required this.time, required this.repeat, this.done=false, this.reminder=true, this.reminderMinutes=30});
  Map<String,dynamic> toJson() => {'id':id,'title':title,'note':note,'date':date,'time':time,'repeat':repeat,'done':done,'reminder':reminder,'reminderMinutes':reminderMinutes};
  factory PlannerTask.fromJson(Map<String,dynamic> j) => PlannerTask(id:j['id'],title:j['title'],note:j['note']??'',date:j['date'],time:j['time']??'',repeat:j['repeat']??'موقتی',done:j['done']??false,reminder:j['reminder']??true,reminderMinutes:j['reminderMinutes']??30);
}

class PlannerHome extends StatefulWidget {
  final ValueChanged<ThemeMode> onTheme;
  const PlannerHome({super.key, required this.onTheme});
  @override
  State<PlannerHome> createState() => _PlannerHomeState();
}

class _PlannerHomeState extends State<PlannerHome> {
  List<PlannerTask> tasks=[];
  DateTime selected=DateTime.now();
  bool reminders=true;
  int reminderMinutes=30;
  String search='';
  bool showSearch=false;
  final persianMonths=['فروردین','اردیبهشت','خرداد','تیر','مرداد','شهریور','مهر','آبان','آذر','دی','بهمن','اسفند'];
  final persianWeek=['دوشنبه','سه‌شنبه','چهارشنبه','پنجشنبه','جمعه','شنبه','یکشنبه'];

  @override
  void initState(){super.initState(); _load();}
  Future<void> _load() async {
    final p=await SharedPreferences.getInstance();
    setState(() { tasks=(p.getStringList('tasks')??[]).map((s)=>PlannerTask.fromJson(jsonDecode(s))).toList(); reminders=p.getBool('reminders')??true; reminderMinutes=p.getInt('reminderMinutes')??30; });
    await _updateHomeWidget();
  }
  Future<void> _save() async { final p=await SharedPreferences.getInstance(); await p.setStringList('tasks',tasks.map((t)=>jsonEncode(t.toJson())).toList()); await p.setBool('reminders',reminders); await p.setInt('reminderMinutes',reminderMinutes); await _updateHomeWidget(); }

  // Gregorian -> Jalali conversion (Borkowski/JDN based).
  List<int> jalali(DateTime d) {
    int gy=d.year, gm=d.month, gd=d.day;
    final gdm=[0,31,59,90,120,151,181,212,243,273,304,334];
    int gy2=gm>2?gy+1:gy;
    int days=355666+365*gy+(gy2+3)~/4-(gy2+99)~/100+(gy2+399)~/400+gd+gdm[gm-1];
    int jy=-1595+33*(days~/12053); days%=12053;
    jy+=4*(days~/1461); days%=1461;
    if(days>365){jy+=(days-1)~/365;days=(days-1)%365;}
    int jm, jd;
    if(days<186){jm=1+days~/31;jd=1+days%31;} else {jm=7+(days-186)~/30;jd=1+(days-186)%30;}
    return [jy,jm,jd];
  }
  // Tabular Islamic calendar approximation; civil lunar dates may differ by a day from local observation.
  List<int> hijri(DateTime d) {
    int jd = _gregorianJdn(d.year,d.month,d.day);
    int l=jd-1948440+10632;
    int n=(l-1)~/10631;
    l=l-10631*n+354;
    int j=((10985-l)~/5316)*((50*l)~/17719)+((l~/5670)*((43*l)~/15238));
    l=l-((30-j)~/15)*((17719*j)~/50)-((j~/16)*((15238*j)~/43))+29;
    int m=(24*l)~/709; int day=l-(709*m)~/24; int year=30*n+j-30;
    return [year,m,day];
  }
  int _gregorianJdn(int y,int m,int d){int a=(14-m)~/12;int yy=y+4800-a;int mm=m+12*a-3;return d+(153*mm+2)~/5+365*yy+yy~/4-yy~/100+yy~/400-32045;}
  String _faDigits(String s)=>s.replaceAll('0','۰').replaceAll('1','۱').replaceAll('2','۲').replaceAll('3','۳').replaceAll('4','۴').replaceAll('5','۵').replaceAll('6','۶').replaceAll('7','۷').replaceAll('8','۸').replaceAll('9','۹');
  String dateLabel(DateTime d){final j=jalali(d);final h=hijri(d);return '${persianMonths[j[1]-1]} ${_faDigits('${j[2]}')}، ${_faDigits('${j[0]}')}';}
  String datesLine(DateTime d){final j=jalali(d);final h=hijri(d);return 'قمری: ${_faDigits('${h[2]}/${h[1]}/${h[0]}')}  •  میلادی: ${_faDigits('${d.day}/${d.month}/${d.year}')}';}
  List<CalendarOccasion> occasionsFor(DateTime d) { final j=jalali(d); return calendarOccasions.where((e)=>e.month==j[1] && e.day==j[2]).toList(); }
  Future<void> _updateHomeWidget() async {
    final now=DateTime.now(); final j=jalali(now);
    final todays=tasks.where((t)=>_taskForDay(t,now)).toList();
    final taskText=todays.isEmpty ? 'کاری برای امروز ثبت نشده' : todays.take(5).map((t)=>'${t.done?'✓':'•'} ${t.title}${t.time.isEmpty?'':' - ${t.time}'}').join('\n');
    await HomeWidget.saveWidgetData<String>('widget_date', '${persianMonths[j[1]-1]} ${_faDigits('${j[2]}')}');
    await HomeWidget.saveWidgetData<String>('widget_tasks', taskText);
    await HomeWidget.updateWidget(name:'CalendarHomeWidgetProvider', androidName:'CalendarHomeWidgetProvider');
  }
  bool _sameDay(DateTime a,DateTime b)=>a.year==b.year&&a.month==b.month&&a.day==b.day;
  bool _taskForDay(PlannerTask t,DateTime d){final base=DateTime.parse(t.date);if(t.repeat=='دائمی'){return base.weekday==d.weekday && !d.isBefore(DateTime(base.year,base.month,base.day));}return _sameDay(base,d);}
  List<PlannerTask> get visibleTasks => tasks.where((t)=>_taskForDay(t,selected)&&t.title.contains(search)).toList()..sort((a,b)=>a.time.compareTo(b.time));

  Future<void> _schedule(PlannerTask task) async {
    if(!reminders||!task.reminder||task.time.isEmpty)return;
    final parts=task.time.split(':'); final base=DateTime.parse(task.date);
    final when=DateTime(base.year,base.month,base.day,int.parse(parts[0]),int.parse(parts[1])).subtract(Duration(minutes: task.reminderMinutes));
    if(when.isBefore(DateTime.now()))return;
    await notifications.zonedSchedule(task.id.hashCode, 'یادآوری کار: ${task.title}', 'تا ${_faDigits('${task.reminderMinutes}')} دقیقه دیگر زمان انجام کار است.', tz.TZDateTime.from(when,tz.local), const NotificationDetails(android: AndroidNotificationDetails('rooznegar_tasks','یادآوری کارها',channelDescription:'یادآوری برنامه‌های روزانه', importance: Importance.high, priority: Priority.high)), androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle, uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime);
  }
  Future<void> _addTask() async {
    final title=TextEditingController(), note=TextEditingController(), reminderInput=TextEditingController(text: '$reminderMinutes');
    TimeOfDay? time; bool recurring=false, reminder=true;
    await showModalBottomSheet(context:context,isScrollControlled:true,builder:(ctx)=>StatefulBuilder(builder:(ctx,setModal)=>Padding(padding:EdgeInsets.fromLTRB(20,20,20,MediaQuery.of(ctx).viewInsets.bottom+20),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text('افزودن کار',style:Theme.of(ctx).textTheme.titleLarge),const SizedBox(height:12),TextField(controller:title,decoration:const InputDecoration(labelText:'عنوان کار',border:OutlineInputBorder())),const SizedBox(height:8),TextField(controller:note,decoration:const InputDecoration(labelText:'توضیحات (اختیاری)',border:OutlineInputBorder())),const SizedBox(height:8),Row(children:[Expanded(child:OutlinedButton.icon(onPressed:()async{final t=await showTimePicker(context:ctx,initialTime:TimeOfDay.now());if(t!=null)setModal(()=>time=t);},icon:const Icon(Icons.schedule),label:Text(time==null?'بدون ساعت':'${time!.format(ctx)}'))),const SizedBox(width:8),Expanded(child:DropdownButtonFormField<bool>(value:recurring,decoration:const InputDecoration(labelText:'نوع کار'),items:const [DropdownMenuItem(value:false,child:Text('موقتی')),DropdownMenuItem(value:true,child:Text('دائمی هفتگی'))],onChanged:(v)=>setModal(()=>recurring=v??false))) ]),SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('یادآوری قبل از کار'),value:reminder,onChanged:(v)=>setModal(()=>reminder=v)),TextField(controller:reminderInput,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'چند دقیقه قبل یادآوری شود؟',helperText:'عدد دلخواه وارد کنید؛ مثلاً ۴۵ یا ۱۲۰',border:OutlineInputBorder())),const SizedBox(height:8),FilledButton(onPressed:(){if(title.text.trim().isEmpty)return;final enteredMinutes=int.tryParse(reminderInput.text.trim())??reminderMinutes;if(enteredMinutes<1||enteredMinutes>10080)return;final t=PlannerTask(id:DateTime.now().microsecondsSinceEpoch.toString(),title:title.text.trim(),note:note.text.trim(),date:'${selected.year.toString().padLeft(4,'0')}-${selected.month.toString().padLeft(2,'0')}-${selected.day.toString().padLeft(2,'0')}',time:time==null?'':'${time!.hour.toString().padLeft(2,'0')}:${time!.minute.toString().padLeft(2,'0')}',repeat:recurring?'دائمی':'موقتی',reminder:reminder,reminderMinutes:enteredMinutes);setState(()=>tasks.add(t));_save();_schedule(t);Navigator.pop(ctx);},child:const Text('ذخیره کار'))]))));
  }
  Future<void> _settings() async {await showModalBottomSheet(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setModal)=>Padding(padding:const EdgeInsets.all(20),child:Column(mainAxisSize:MainAxisSize.min,children:[Text('تنظیمات',style:Theme.of(ctx).textTheme.titleLarge),SwitchListTile(title:const Text('فعال بودن اعلان‌ها'),value:reminders,onChanged:(v){setState(()=>reminders=v);setModal(()=>{});_save();}),ListTile(title:const Text('زمان یادآوری قبل از کار'),trailing:DropdownButton<int>(value:reminderMinutes,items:const [15,30,45,60].map((v)=>DropdownMenuItem(value:v,child:Text('$v دقیقه'))).toList(),onChanged:(v){if(v!=null){setState(()=>reminderMinutes=v);setModal(()=>{});_save();}})),ListTile(title:const Text('نام برنامه'),subtitle:const Text('تقویم'),leading:const Icon(Icons.calendar_month)),ListTile(title:const Text('طراحی و توسعه'),subtitle:const Text('امیر محمد رجبی'),leading:const Icon(Icons.person_outline)),ListTile(title:const Text('ظاهر برنامه'),trailing:PopupMenuButton<ThemeMode>(onSelected:widget.onTheme,itemBuilder:(_)=>const [PopupMenuItem(value:ThemeMode.light,child:Text('روشن')),PopupMenuItem(value:ThemeMode.dark,child:Text('تاریک')),PopupMenuItem(value:ThemeMode.system,child:Text('پیروی از دستگاه'))],child:const Icon(Icons.palette_outlined)))]))));}
  @override
  Widget build(BuildContext context){final j=jalali(selected);return Directionality(textDirection:TextDirection.rtl,child:Scaffold(appBar:AppBar(title:const Text('تقویم'),actions:[IconButton(onPressed:()=>setState(()=>showSearch=!showSearch),icon:const Icon(Icons.search)),IconButton(onPressed:_settings,icon:const Icon(Icons.settings_outlined))]),floatingActionButton:FloatingActionButton.extended(onPressed:_addTask,icon:const Icon(Icons.add),label:const Text('کار جدید')),body:Column(children:[if(showSearch)Padding(padding:const EdgeInsets.all(12),child:TextField(onChanged:(v)=>setState(()=>search=v),decoration:const InputDecoration(hintText:'جست‌وجوی کارها',prefixIcon:Icon(Icons.search),border:OutlineInputBorder()))),Padding(padding:const EdgeInsets.fromLTRB(16,8,16,12),child:Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[IconButton(onPressed:()=>setState(()=>selected=selected.subtract(const Duration(days:1))),icon:const Icon(Icons.chevron_right)),Column(children:[Text(dateLabel(selected),style:Theme.of(context).textTheme.titleLarge),Text(datesLine(selected),style:Theme.of(context).textTheme.bodySmall)]),IconButton(onPressed:()=>setState(()=>selected=selected.add(const Duration(days:1))),icon:const Icon(Icons.chevron_left))]),const SizedBox(height:12),Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text(persianWeek[(selected.weekday-1)%7]),Text('روز ${_faDigits('${j[2]}')} از ماه')]),const SizedBox(height:8),OutlinedButton(onPressed:()=>setState(()=>selected=DateTime.now()),child:const Text('رفتن به امروز'))])))),if(occasionsFor(selected).isNotEmpty) Padding(padding:const EdgeInsets.fromLTRB(16,0,16,8),child:Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text('مناسبت‌های این روز',style:Theme.of(context).textTheme.titleSmall),const SizedBox(height:6),...occasionsFor(selected).map((e)=>Row(children:[Icon(e.holiday?Icons.event_busy:Icons.event_note,size:18,color:e.holiday?Colors.red:Theme.of(context).colorScheme.primary),const SizedBox(width:8),Expanded(child:Text(e.title)),if(e.holiday) const Text('تعطیل',style:TextStyle(color:Colors.red,fontWeight:FontWeight.bold))]))])))),
Padding(padding:const EdgeInsets.symmetric(horizontal:16,vertical:4),child:Row(children:[Text('برنامه‌های این روز',style:Theme.of(context).textTheme.titleMedium),const Spacer(),Text('${_faDigits('${visibleTasks.length}')} کار',style:Theme.of(context).textTheme.bodySmall)])),Expanded(child:visibleTasks.isEmpty?Center(child:Column(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.event_available_outlined,size:52,color:Theme.of(context).colorScheme.primary),const SizedBox(height:8),const Text('برای این روز کاری ثبت نشده است')])):ListView.builder(padding:const EdgeInsets.fromLTRB(12,4,12,90),itemCount:visibleTasks.length,itemBuilder:(ctx,i){final t=visibleTasks[i];return Card(child:ListTile(leading:Checkbox(value:t.done,onChanged:(v){setState(()=>t.done=v??false);_save();}),title:Text(t.title,style:TextStyle(decoration:t.done?TextDecoration.lineThrough:null)),subtitle:Text('${t.time.isEmpty?'بدون ساعت':_faDigits(t.time)}  •  ${t.repeat}${t.note.isEmpty?'':'\n${t.note}'}'),isThreeLine:t.note.isNotEmpty,trailing:IconButton(icon:const Icon(Icons.delete_outline),onPressed:(){setState(()=>tasks.removeWhere((x)=>x.id==t.id));notifications.cancel(t.id.hashCode);_save();})));}))]));}
}
