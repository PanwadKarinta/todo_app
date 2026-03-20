import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('th', null);
  runApp(MyApp());
}

// ─────────────────────────────────────────
// Model
// ─────────────────────────────────────────
class Todo {
  String title;
  bool isDone;
  DateTime? dueDate;
  DateTime createdAt;

  Todo({
    required this.title,
    this.isDone = false,
    this.dueDate,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'title': title,
        'isDone': isDone,
        'dueDate': dueDate?.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory Todo.fromJson(Map<String, dynamic> json) {
    return Todo(
      title: json['title'],
      isDone: json['isDone'],
      dueDate: json['dueDate'] != null
          ? DateTime.parse(json['dueDate'])
          : null,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'])
          : DateTime.now(),
    );
  }

  bool get isOverdue =>
      dueDate != null &&
      !isDone &&
      dueDate!.isBefore(DateTime.now());
}

// ─────────────────────────────────────────
// Theme
// ─────────────────────────────────────────
class AppTheme {
  static const Color bg = Color(0xFF0F0F14);
  static const Color surface = Color(0xFF1A1A24);
  static const Color card = Color(0xFF22222F);
  static const Color accent = Color(0xFF7C6FFF);
  static const Color accentSoft = Color(0x337C6FFF);
  static const Color textPrimary = Color(0xFFEEEEF5);
  static const Color textSecondary = Color(0xFF8888AA);
  static const Color success = Color(0xFF4ECBA8);
  static const Color warning = Color(0xFFFF7C5C);
  static const Color divider = Color(0xFF2A2A3A);

  static ThemeData get theme => ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: bg,
        fontFamily: 'Sarabun', // รองรับภาษาไทย
        colorScheme: const ColorScheme.dark(
          primary: accent,
          surface: surface,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: bg,
          elevation: 0,
          centerTitle: false,
          titleTextStyle: TextStyle(
            color: textPrimary,
            fontSize: 22,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
        ),
        checkboxTheme: CheckboxThemeData(
          fillColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return success;
            }
            return Colors.transparent;
          }),
          checkColor: WidgetStateProperty.all(Colors.white),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(5),
          ),
          side: const BorderSide(color: textSecondary, width: 1.5),
        ),
      );
}

// ─────────────────────────────────────────
// App
// ─────────────────────────────────────────
class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Todo',
      theme: AppTheme.theme,
      home: const TodoPage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

// ─────────────────────────────────────────
// Page
// ─────────────────────────────────────────
class TodoPage extends StatefulWidget {
  const TodoPage({super.key});

  @override
  State<TodoPage> createState() => _TodoPageState();
}

class _TodoPageState extends State<TodoPage>
    with SingleTickerProviderStateMixin {
  List<Todo> todos = [];
  final TextEditingController _titleCtrl = TextEditingController();
  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;
  late AnimationController _fabAnim;

  @override
  void initState() {
    super.initState();
    _fabAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    loadData();
  }

  @override
  void dispose() {
    _fabAnim.dispose();
    _titleCtrl.dispose();
    super.dispose();
  }

  // ── Persistence ──────────────────────────
  Future<void> saveData() async {
    final prefs = await SharedPreferences.getInstance();
    final data = todos.map((e) => jsonEncode(e.toJson())).toList();
    prefs.setStringList('todos_v2', data);
  }

  Future<void> loadData() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getStringList('todos_v2');
    if (data != null) {
      setState(() {
        todos = data.map((e) => Todo.fromJson(jsonDecode(e))).toList();
      });
    }
  }

  // ── CRUD ─────────────────────────────────
  void _addTodo() async {
    _selectedDate = null;
    _selectedTime = null;
    _titleCtrl.clear();

    final result = await _showTodoDialog(
      title: 'เพิ่มงานใหม่',
      confirmLabel: 'เพิ่ม',
    );

    if (result != null && result.isNotEmpty) {
      setState(() {
        todos.insert(
          0,
          Todo(
            title: result,
            dueDate: _buildDueDateTime(),
          ),
        );
      });
      saveData();
    }
  }

  void _editTodo(int index) async {
    _titleCtrl.text = todos[index].title;
    _selectedDate = todos[index].dueDate;
    _selectedTime = todos[index].dueDate != null
        ? TimeOfDay.fromDateTime(todos[index].dueDate!)
        : null;

    final result = await _showTodoDialog(
      title: 'แก้ไขงาน',
      confirmLabel: 'บันทึก',
    );

    if (result != null) {
      setState(() {
        todos[index].title = result;
        todos[index].dueDate = _buildDueDateTime();
      });
      saveData();
    }
  }

  void _deleteTodo(int index) {
    final removed = todos[index];
    setState(() => todos.removeAt(index));
    saveData();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppTheme.card,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Text(
          'ลบ "${removed.title}" แล้ว',
          style: const TextStyle(color: AppTheme.textPrimary),
        ),
        action: SnackBarAction(
          label: 'เลิกทำ',
          textColor: AppTheme.accent,
          onPressed: () {
            setState(() => todos.insert(index, removed));
            saveData();
          },
        ),
      ),
    );
  }

  DateTime? _buildDueDateTime() {
    if (_selectedDate == null) return null;
    final t = _selectedTime ?? const TimeOfDay(hour: 9, minute: 0);
    return DateTime(
      _selectedDate!.year,
      _selectedDate!.month,
      _selectedDate!.day,
      t.hour,
      t.minute,
    );
  }

  // ── Dialog ────────────────────────────────
  Future<String?> _showTodoDialog({
    required String title,
    required String confirmLabel,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _TodoInputSheet(
        titleCtrl: _titleCtrl,
        initialDate: _selectedDate,
        initialTime: _selectedTime,
        dialogTitle: title,
        confirmLabel: confirmLabel,
        onDateChanged: (d) => _selectedDate = d,
        onTimeChanged: (t) => _selectedTime = t,
      ),
    );
  }

  // ── Build ─────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final pending = todos.where((t) => !t.isDone).toList();
    final done = todos.where((t) => t.isDone).toList();

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('My Tasks'),
            Text(
              DateFormat('EEEE, d MMMM y', 'th').format(DateTime.now()),
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.textSecondary,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
        actions: [
          _StatsChip(total: todos.length, done: done.length),
          const SizedBox(width: 16),
        ],
      ),
      body: todos.isEmpty
          ? _EmptyState()
          : ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              children: [
                if (pending.isNotEmpty) ...[
                  _SectionHeader(
                    label: 'ค้างอยู่',
                    count: pending.length,
                    color: AppTheme.accent,
                  ),
                  const SizedBox(height: 8),
                  ...pending.map((todo) {
                    final index = todos.indexOf(todo);
                    return _TodoCard(
                      key: ValueKey(todo.hashCode),
                      todo: todo,
                      onCheck: (val) {
                        setState(() => todo.isDone = val!);
                        saveData();
                      },
                      onEdit: () => _editTodo(index),
                      onDelete: () => _deleteTodo(index),
                    );
                  }),
                  const SizedBox(height: 16),
                ],
                if (done.isNotEmpty) ...[
                  _SectionHeader(
                    label: 'เสร็จแล้ว',
                    count: done.length,
                    color: AppTheme.success,
                  ),
                  const SizedBox(height: 8),
                  ...done.map((todo) {
                    final index = todos.indexOf(todo);
                    return _TodoCard(
                      key: ValueKey(todo.hashCode),
                      todo: todo,
                      onCheck: (val) {
                        setState(() => todo.isDone = val!);
                        saveData();
                      },
                      onEdit: () => _editTodo(index),
                      onDelete: () => _deleteTodo(index),
                    );
                  }),
                ],
                const SizedBox(height: 80),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addTodo,
        backgroundColor: AppTheme.accent,
        foregroundColor: Colors.white,
        elevation: 0,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'เพิ่มงาน',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────
// Bottom Sheet Input
// ─────────────────────────────────────────
class _TodoInputSheet extends StatefulWidget {
  final TextEditingController titleCtrl;
  final DateTime? initialDate;
  final TimeOfDay? initialTime;
  final String dialogTitle;
  final String confirmLabel;
  final ValueChanged<DateTime?> onDateChanged;
  final ValueChanged<TimeOfDay?> onTimeChanged;

  const _TodoInputSheet({
    required this.titleCtrl,
    required this.initialDate,
    required this.initialTime,
    required this.dialogTitle,
    required this.confirmLabel,
    required this.onDateChanged,
    required this.onTimeChanged,
  });

  @override
  State<_TodoInputSheet> createState() => _TodoInputSheetState();
}

class _TodoInputSheetState extends State<_TodoInputSheet> {
  DateTime? _date;
  TimeOfDay? _time;

  @override
  void initState() {
    super.initState();
    _date = widget.initialDate;
    _time = widget.initialTime;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: AppTheme.accent,
            surface: AppTheme.card,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() => _date = picked);
      widget.onDateChanged(picked);
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 9, minute: 0),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: AppTheme.accent,
            surface: AppTheme.card,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() => _time = picked);
      widget.onTimeChanged(picked);
    }
  }

  void _clearDate() {
    setState(() {
      _date = null;
      _time = null;
    });
    widget.onDateChanged(null);
    widget.onTimeChanged(null);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottom),
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Handle bar
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.divider,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),

          Text(
            widget.dialogTitle,
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),

          // Title input
          Container(
            decoration: BoxDecoration(
              color: AppTheme.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.divider),
            ),
            child: TextField(
              controller: widget.titleCtrl,
              autofocus: true,
              style: const TextStyle(color: AppTheme.textPrimary),
              decoration: const InputDecoration(
                hintText: 'ชื่องาน...',
                hintStyle: TextStyle(color: AppTheme.textSecondary),
                border: InputBorder.none,
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Date & Time row
          Row(
            children: [
              Expanded(
                child: _PickerButton(
                  icon: Icons.calendar_today_rounded,
                  label: _date != null
                      ? DateFormat('d MMM y', 'th').format(_date!)
                      : 'กำหนดวัน',
                  active: _date != null,
                  onTap: _pickDate,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _PickerButton(
                  icon: Icons.access_time_rounded,
                  label: _time != null
                      ? _time!.format(context)
                      : 'กำหนดเวลา',
                  active: _time != null,
                  onTap: _date != null ? _pickTime : null,
                ),
              ),
              if (_date != null) ...[
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: _clearDate,
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.card,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.divider),
                    ),
                    child: const Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 20),

          // Confirm button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () =>
                  Navigator.pop(context, widget.titleCtrl.text.trim()),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.accent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
              ),
              child: Text(
                widget.confirmLabel,
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────
// Widgets
// ─────────────────────────────────────────
class _SectionHeader extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _SectionHeader(
      {required this.label, required this.count, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 16,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w700,
            fontSize: 13,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(width: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: color.withOpacity(0.15),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            '$count',
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _TodoCard extends StatelessWidget {
  final Todo todo;
  final ValueChanged<bool?> onCheck;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _TodoCard({
    super.key,
    required this.todo,
    required this.onCheck,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isDone = todo.isDone;
    final isOverdue = todo.isOverdue;

    return Dismissible(
      key: key!,
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: AppTheme.warning.withOpacity(0.2),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Icon(Icons.delete_outline_rounded,
            color: AppTheme.warning, size: 22),
      ),
      onDismissed: (_) => onDelete(),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: AppTheme.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isOverdue
                ? AppTheme.warning.withOpacity(0.5)
                : isDone
                    ? AppTheme.success.withOpacity(0.2)
                    : AppTheme.divider,
            width: 1,
          ),
        ),
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          leading: SizedBox(
            width: 24,
            child: Checkbox(
              value: isDone,
              onChanged: onCheck,
            ),
          ),
          title: Text(
            todo.title,
            style: TextStyle(
              color: isDone
                  ? AppTheme.textSecondary
                  : AppTheme.textPrimary,
              decoration: isDone ? TextDecoration.lineThrough : null,
              decorationColor: AppTheme.textSecondary,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
          subtitle: todo.dueDate != null
              ? Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      Icon(
                        isOverdue
                            ? Icons.warning_amber_rounded
                            : Icons.schedule_rounded,
                        size: 12,
                        color: isOverdue
                            ? AppTheme.warning
                            : AppTheme.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _formatDue(todo.dueDate!),
                        style: TextStyle(
                          fontSize: 12,
                          color: isOverdue
                              ? AppTheme.warning
                              : AppTheme.textSecondary,
                          fontWeight: isOverdue
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                )
              : null,
          trailing: isDone
              ? IconButton(
                  icon: const Icon(Icons.delete_outline_rounded,
                      size: 20, color: AppTheme.textSecondary),
                  onPressed: onDelete,
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit_outlined,
                          size: 18, color: AppTheme.textSecondary),
                      onPressed: onEdit,
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline_rounded,
                          size: 18, color: AppTheme.textSecondary),
                      onPressed: onDelete,
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  String _formatDue(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(dt.year, dt.month, dt.day);
    final diff = due.difference(today).inDays;

    String dayLabel;
    if (diff == 0) {
      dayLabel = 'วันนี้';
    } else if (diff == 1) {
      dayLabel = 'พรุ่งนี้';
    } else if (diff == -1) {
      dayLabel = 'เมื่อวาน';
    } else if (diff < 0) {
      dayLabel = 'เลยมาแล้ว ${-diff} วัน';
    } else {
      dayLabel = DateFormat('d MMM', 'th').format(dt);
    }

    final timeStr = DateFormat('HH:mm').format(dt);
    return '$dayLabel · $timeStr';
  }
}

class _PickerButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback? onTap;

  const _PickerButton({
    required this.icon,
    required this.label,
    required this.active,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: active ? AppTheme.accentSoft : AppTheme.card,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active ? AppTheme.accent : AppTheme.divider,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 15,
              color: disabled
                  ? AppTheme.textSecondary.withOpacity(0.4)
                  : active
                      ? AppTheme.accent
                      : AppTheme.textSecondary,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  color: disabled
                      ? AppTheme.textSecondary.withOpacity(0.4)
                      : active
                          ? AppTheme.accent
                          : AppTheme.textSecondary,
                  fontWeight:
                      active ? FontWeight.w600 : FontWeight.normal,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsChip extends StatelessWidget {
  final int total;
  final int done;

  const _StatsChip({required this.total, required this.done});

  @override
  Widget build(BuildContext context) {
    if (total == 0) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Text(
        '$done/$total',
        style: const TextStyle(
          fontSize: 12,
          color: AppTheme.textSecondary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: AppTheme.accentSoft,
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Icon(
              Icons.checklist_rounded,
              color: AppTheme.accent,
              size: 40,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'ยังไม่มีงาน',
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'กดปุ่ม + เพื่อเพิ่มงานใหม่',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}