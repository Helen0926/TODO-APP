import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

void main() => runApp(TodoApp());

// 全域狀態管理器（簡化版）
class AppState {
  static bool _isDarkMode = false;
  
  static bool get isDarkMode => _isDarkMode;
  
  static void setDarkMode(bool value) {
    _isDarkMode = value;
  }
}

// 待辦事項資料模型
class Todo {
  String id;
  String text;
  bool isDone;
  DateTime createdAt;
  DateTime? dueDate;
  String category;

  Todo({
    required this.text,
    this.isDone = false,
    this.dueDate,
    this.category = '一般',
  }) : id = DateTime.now().millisecondsSinceEpoch.toString(),
       createdAt = DateTime.now();

  // 複製方法，用於編輯
  Todo copyWith({
    String? text,
    bool? isDone,
    DateTime? dueDate,
    String? category,
  }) {
    return Todo(
      text: text ?? this.text,
      isDone: isDone ?? this.isDone,
      dueDate: dueDate ?? this.dueDate,
      category: category ?? this.category,
    )..id = this.id
     ..createdAt = this.createdAt;
  }

  // 轉換為 JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'text': text,
      'isDone': isDone,
      'createdAt': createdAt.toIso8601String(),
      'dueDate': dueDate?.toIso8601String(),
      'category': category,
    };
  }

  // 從 JSON 建立物件
  factory Todo.fromJson(Map<String, dynamic> json) {
    return Todo(
      text: json['text'],
      isDone: json['isDone'] ?? false,
      dueDate: json['dueDate'] != null ? DateTime.parse(json['dueDate']) : null,
      category: json['category'] ?? '一般',
    )
      ..id = json['id']
      ..createdAt = DateTime.parse(json['createdAt']);
  }
}

class TodoApp extends StatefulWidget {
  @override
  _TodoAppState createState() => _TodoAppState();
}

class _TodoAppState extends State<TodoApp> {
  bool _isDarkMode = AppState.isDarkMode;

  @override
  void initState() {
    super.initState();
    _loadThemePreference();
  }

  // 載入主題設定
  void _loadThemePreference() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _isDarkMode = prefs.getBool('isDarkMode') ?? false;
      AppState.setDarkMode(_isDarkMode);
    });
  }

  // 儲存主題設定
  void _saveThemePreference(bool isDark) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isDarkMode', isDark);
  }

  void _toggleTheme() {
    setState(() {
      _isDarkMode = !_isDarkMode;
    });
    AppState.setDarkMode(_isDarkMode);
    _saveThemePreference(_isDarkMode);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '簡易待辦清單',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        visualDensity: VisualDensity.adaptivePlatformDensity,
        brightness: Brightness.light,
        scaffoldBackgroundColor: Colors.white,
        cardColor: Colors.white,
      ),
      darkTheme: ThemeData(
        primarySwatch: Colors.blue,
        visualDensity: VisualDensity.adaptivePlatformDensity,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: Colors.grey[900],
        cardColor: Colors.grey[800],
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.grey[850],
          foregroundColor: Colors.white,
        ),
      ),
      themeMode: _isDarkMode ? ThemeMode.dark : ThemeMode.light,
      home: TodoList(
        isDarkMode: _isDarkMode,
        onThemeToggle: _toggleTheme,
      ),
    );
  }
}

class TodoList extends StatefulWidget {
  final bool isDarkMode;
  final VoidCallback onThemeToggle;

  const TodoList({
    Key? key,
    required this.isDarkMode,
    required this.onThemeToggle,
  }) : super(key: key);

  @override
  _TodoListState createState() => _TodoListState();
}

class _TodoListState extends State<TodoList> with TickerProviderStateMixin {
  final List<Todo> _todos = [];
  final List<Todo> _deletedTodos = [];
  final TextEditingController _controller = TextEditingController();
  final GlobalKey<AnimatedListState> _listKey = GlobalKey<AnimatedListState>();
  
  String _selectedCategory = '一般';
  final List<String> _categories = ['一般', '工作', '生活', '學習', '運動'];
  
  bool _isLoading = true;

  // 動畫控制器
  late AnimationController _fabAnimationController;
  late Animation<double> _fabAnimation;

  @override
  void initState() {
    super.initState();
    _fabAnimationController = AnimationController(
      duration: Duration(milliseconds: 300),
      vsync: this,
    );
    _fabAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fabAnimationController, curve: Curves.elasticOut),
    );
    _loadData();
  }

  // 載入資料
  void _loadData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // 載入待辦清單
      final todosJson = prefs.getString('todos');
      if (todosJson != null) {
        final List<dynamic> todosList = json.decode(todosJson);
        setState(() {
          _todos.clear();
          _todos.addAll(todosList.map((json) => Todo.fromJson(json)));
        });
      }

      // 載入垃圾桶
      final deletedTodosJson = prefs.getString('deletedTodos');
      if (deletedTodosJson != null) {
        final List<dynamic> deletedTodosList = json.decode(deletedTodosJson);
        setState(() {
          _deletedTodos.clear();
          _deletedTodos.addAll(deletedTodosList.map((json) => Todo.fromJson(json)));
        });
      }

      // 載入選中的分類
      final selectedCategory = prefs.getString('selectedCategory');
      if (selectedCategory != null) {
        setState(() {
          _selectedCategory = selectedCategory;
        });
      }
    } catch (e) {
      print('載入資料時發生錯誤: $e');
      _showSnackBar('❌ 載入資料時發生錯誤', Colors.red);
    } finally {
      setState(() {
        _isLoading = false;
      });
      _fabAnimationController.forward();
    }
  }

  // 儲存資料
  void _saveData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // 儲存待辦清單
      final todosJson = json.encode(_todos.map((todo) => todo.toJson()).toList());
      await prefs.setString('todos', todosJson);

      // 儲存垃圾桶
      final deletedTodosJson = json.encode(_deletedTodos.map((todo) => todo.toJson()).toList());
      await prefs.setString('deletedTodos', deletedTodosJson);

      // 儲存選中的分類
      await prefs.setString('selectedCategory', _selectedCategory);
    } catch (e) {
      print('儲存資料時發生錯誤: $e');
      _showSnackBar('❌ 儲存資料時發生錯誤', Colors.red);
    }
  }

  void _addTodo() {
    if (_controller.text.trim().isEmpty) return;
    
    final newTodo = Todo(
      text: _controller.text.trim(),
      category: _selectedCategory,
    );

    setState(() {
      _todos.insert(0, newTodo);
      _controller.clear();
    });

    // 新增動畫
    _listKey.currentState?.insertItem(0, duration: Duration(milliseconds: 500));
    
    // 儲存資料
    _saveData();
    
    // 成功反饋
    _showSnackBar('✅ 待辦事項已新增', Colors.green);
  }

  void _toggleDone(int index) {
    setState(() {
      _todos[index] = _todos[index].copyWith(isDone: !_todos[index].isDone);
    });

    // 儲存資料
    _saveData();

    // 完成反饋
    if (_todos[index].isDone) {
      _showSnackBar('🎉 恭喜完成任務！', Colors.blue);
    }
  }

  void _removeTodo(int index) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Icon(Icons.warning_amber, color: Colors.orange),
              SizedBox(width: 8),
              Text('確認刪除'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('確定要刪除這個待辦事項嗎？'),
              SizedBox(height: 8),
              Container(
                padding: EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey[700] : Colors.grey[100],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '"${_todos[index].text}"',
                  style: TextStyle(
                    fontStyle: FontStyle.italic,
                    color: isDark ? Colors.grey[200] : Colors.grey[800],
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              child: Text('取消'),
              onPressed: () => Navigator.of(context).pop(),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: Text('刪除'),
              onPressed: () {
                _removeTodoWithAnimation(index);
                Navigator.of(context).pop();
              },
            ),
          ],
        );
      },
    );
  }

  void _removeTodoWithAnimation(int index) {
    final removedTodo = _todos[index];
    
    setState(() {
      _todos.removeAt(index);
      _deletedTodos.insert(0, removedTodo);
    });

    _listKey.currentState?.removeItem(
      index,
      (context, animation) => _buildRemovedItem(removedTodo, animation),
      duration: Duration(milliseconds: 300),
    );

    // 儲存資料
    _saveData();

    // 顯示撤銷選項的 SnackBar
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('🗑️ 待辦事項已刪除'),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: Duration(seconds: 4),
        action: SnackBarAction(
          label: '撤銷',
          textColor: Colors.white,
          onPressed: () {
            _restoreTodo(removedTodo);
          },
        ),
      ),
    );
  }

  Widget _buildRemovedItem(Todo todo, Animation<double> animation) {
    return FadeTransition(
      opacity: animation,
      child: SizeTransition(
        sizeFactor: animation,
        child: _buildTodoCard(todo, 0, true),
      ),
    );
  }

  void _editTodo(int index) {
    final todo = _todos[index];
    final editController = TextEditingController(text: todo.text);
    String selectedCategory = todo.category;

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Row(
                children: [
                  Icon(Icons.edit, color: Colors.blue),
                  SizedBox(width: 8),
                  Text('編輯待辦事項'),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: editController,
                    decoration: InputDecoration(
                      labelText: '待辦事項內容',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 2,
                  ),
                  SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: selectedCategory,
                    decoration: InputDecoration(
                      labelText: '分類',
                      border: OutlineInputBorder(),
                    ),
                    items: _categories.map((category) {
                      return DropdownMenuItem(
                        value: category,
                        child: Text(category),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setDialogState(() {
                        selectedCategory = value!;
                      });
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  child: Text('取消'),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                ElevatedButton(
                  child: Text('儲存'),
                  onPressed: () {
                    if (editController.text.trim().isNotEmpty) {
                      setState(() {
                        _todos[index] = _todos[index].copyWith(
                          text: editController.text.trim(),
                          category: selectedCategory,
                        );
                      });
                      _saveData(); // 儲存資料
                      Navigator.of(context).pop();
                      _showSnackBar('✏️ 待辦事項已更新', Colors.blue);
                    }
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _clearCompleted() {
    final completedTodos = _todos.where((todo) => todo.isDone).toList();
    final completedCount = completedTodos.length;
    
    setState(() {
      _todos.removeWhere((todo) => todo.isDone);
      for (var todo in completedTodos) {
        _deletedTodos.insert(0, todo);
      }
    });
    
    _saveData(); // 儲存資料
    _showSnackBar('🧹 已清除 $completedCount 個已完成項目', Colors.orange);
  }

  void _restoreTodo(Todo todo) {
    setState(() {
      _deletedTodos.remove(todo);
      _todos.insert(0, todo);
    });
    _listKey.currentState?.insertItem(0, duration: Duration(milliseconds: 500));
    _saveData(); // 儲存資料
    _showSnackBar('↩️ 項目已復原', Colors.green);
  }

  void _permanentlyDelete(Todo todo) {
    setState(() {
      _deletedTodos.remove(todo);
    });
    _saveData(); // 儲存資料
    _showSnackBar('🗑️ 項目已永久刪除', Colors.red);
  }

  void _emptyTrash() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Icon(Icons.warning_amber, color: Colors.red),
              SizedBox(width: 8),
              Text('清空垃圾桶'),
            ],
          ),
          content: Text('確定要永久刪除垃圾桶中的所有項目嗎？此操作無法復原！'),
          actions: [
            TextButton(
              child: Text('取消'),
              onPressed: () => Navigator.of(context).pop(),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: Text('清空'),
              onPressed: () {
                setState(() {
                  _deletedTodos.clear();
                });
                _saveData(); // 儲存資料
                Navigator.of(context).pop();
                _showSnackBar('🗑️ 垃圾桶已清空', Colors.red);
              },
            ),
          ],
        );
      },
    );
  }

  void _showTrash() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          maxChildSize: 0.9,
          minChildSize: 0.5,
          builder: (context, scrollController) {
            return Column(
              children: [
                Container(
                  padding: EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline, size: 28),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '垃圾桶 (${_deletedTodos.length})',
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                        ),
                      ),
                      if (_deletedTodos.isNotEmpty)
                        TextButton.icon(
                          onPressed: _emptyTrash,
                          icon: Icon(Icons.clear_all, size: 18),
                          label: Text('清空'),
                          style: TextButton.styleFrom(foregroundColor: Colors.red),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: _deletedTodos.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.delete_outline,
                                size: 64,
                                color: Colors.grey[400],
                              ),
                              SizedBox(height: 16),
                              Text(
                                '垃圾桶是空的',
                                style: TextStyle(
                                  fontSize: 18,
                                  color: Colors.grey[600],
                                ),
                              ),
                              SizedBox(height: 8),
                              Text(
                                '刪除的項目會出現在這裡',
                                style: TextStyle(color: Colors.grey[500]),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          controller: scrollController,
                          itemCount: _deletedTodos.length,
                          itemBuilder: (context, index) {
                            final todo = _deletedTodos[index];
                            return Card(
                              margin: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                              child: ListTile(
                                title: Text(
                                  todo.text,
                                  style: TextStyle(
                                    decoration: TextDecoration.lineThrough,
                                    color: Colors.grey[600],
                                  ),
                                ),
                                subtitle: Row(
                                  children: [
                                    Container(
                                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.grey.withOpacity(0.2),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        todo.category,
                                        style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                                      ),
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      _formatDate(todo.createdAt),
                                      style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                                    ),
                                  ],
                                ),
                                leading: Icon(Icons.restore_from_trash, color: Colors.grey),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: Icon(Icons.restore, color: Colors.green[400]),
                                      onPressed: () {
                                        _restoreTodo(todo);
                                        Navigator.of(context).pop();
                                      },
                                      tooltip: '復原',
                                    ),
                                    IconButton(
                                      icon: Icon(Icons.delete_forever, color: Colors.red[400]),
                                      onPressed: () {
                                        showDialog(
                                          context: context,
                                          builder: (context) => AlertDialog(
                                            title: Text('永久刪除'),
                                            content: Text('確定要永久刪除這個項目嗎？'),
                                            actions: [
                                              TextButton(
                                                child: Text('取消'),
                                                onPressed: () => Navigator.of(context).pop(),
                                              ),
                                              ElevatedButton(
                                                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                                                child: Text('刪除'),
                                                onPressed: () {
                                                  _permanentlyDelete(todo);
                                                  Navigator.of(context).pop();
                                                },
                                              ),
                                            ],
                                          ),
                                        );
                                      },
                                      tooltip: '永久刪除',
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: Duration(seconds: 2),
      ),
    );
  }

  int get _completedCount => _todos.where((todo) => todo.isDone).length;
  int get _remainingCount => _todos.length - _completedCount;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    // 顯示載入畫面
    if (_isLoading) {
      return Scaffold(
        backgroundColor: isDark ? Colors.grey[900] : Colors.white,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Colors.blue),
              ),
              SizedBox(height: 16),
              Text(
                '載入資料中...',
                style: TextStyle(
                  fontSize: 16,
                  color: isDark ? Colors.grey[300] : Colors.grey[600],
                ),
              ),
            ],
          ),
        ),
      );
    }
    
    return Scaffold(
      appBar: AppBar(
        title: Text('簡易待辦清單'),
        elevation: 2,
        actions: [
          // 垃圾桶按鈕
          Stack(
            children: [
              IconButton(
                icon: Icon(Icons.delete_outline),
                onPressed: _showTrash,
                tooltip: '垃圾桶',
              ),
              if (_deletedTodos.isNotEmpty)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    padding: EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: Colors.red,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    constraints: BoxConstraints(
                      minWidth: 16,
                      minHeight: 16,
                    ),
                    child: Text(
                      '${_deletedTodos.length}',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
          // 主題切換按鈕
          IconButton(
            icon: Icon(
              widget.isDarkMode ? Icons.light_mode : Icons.dark_mode,
            ),
            onPressed: widget.onThemeToggle,
            tooltip: widget.isDarkMode ? '切換到亮色模式' : '切換到深色模式',
          ),
        ],
      ),
      body: Column(
        children: [
          // 輸入區域
          Container(
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? Colors.grey[850] : Colors.grey[50],
              boxShadow: [
                BoxShadow(
                  color: (isDark ? Colors.black : Colors.grey).withOpacity(0.1),
                  spreadRadius: 1,
                  blurRadius: 3,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        decoration: InputDecoration(
                          labelText: '輸入新待辦事項',
                          border: OutlineInputBorder(),
                          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                        onSubmitted: (_) => _addTodo(),
                      ),
                    ),
                    SizedBox(width: 8),
                    ScaleTransition(
                      scale: _fabAnimation,
                      child: ElevatedButton(
                        onPressed: _addTodo,
                        child: Icon(Icons.add),
                        style: ElevatedButton.styleFrom(
                          shape: CircleBorder(),
                          padding: EdgeInsets.all(12),
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 12),
                // 分類選擇
                Container(
                  width: double.infinity,
                  child: DropdownButtonFormField<String>(
                    value: _selectedCategory,
                    decoration: InputDecoration(
                      labelText: '分類',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    items: _categories.map((category) {
                      return DropdownMenuItem(
                        value: category,
                        child: Text(category),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setState(() {
                        _selectedCategory = value!;
                      });
                      _saveData(); // 儲存選中的分類
                    },
                  ),
                ),
              ],
            ),
          ),

          // 統計資訊
          if (_todos.isNotEmpty)
            Container(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '剩餘: $_remainingCount 項 | 已完成: $_completedCount 項',
                    style: TextStyle(
                      color: isDark ? Colors.grey[300] : Colors.grey[600],
                    ),
                  ),
                  if (_completedCount > 0)
                    TextButton.icon(
                      onPressed: _clearCompleted,
                      icon: Icon(Icons.cleaning_services, size: 18),
                      label: Text('清除已完成'),
                    ),
                ],
              ),
            ),

          // 待辦清單
          Expanded(
            child: _todos.isEmpty
                ? _buildEmptyState(isDark)
                : AnimatedList(
                    key: _listKey,
                    initialItemCount: _todos.length,
                    itemBuilder: (context, index, animation) {
                      if (index >= _todos.length) return Container();
                      return SlideTransition(
                        position: animation.drive(
                          Tween<Offset>(begin: Offset(1.0, 0.0), end: Offset.zero)
                            .chain(CurveTween(curve: Curves.easeOutCubic)),
                        ),
                        child: _buildTodoCard(_todos[index], index, false),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: 1.0),
            duration: Duration(milliseconds: 1000),
            builder: (context, value, child) {
              return Transform.scale(
                scale: value,
                child: Opacity(
                  opacity: value,
                  child: Icon(
                    Icons.check_circle_outline,
                    size: 64,
                    color: isDark ? Colors.grey[600] : Colors.grey[400],
                  ),
                ),
              );
            },
          ),
          SizedBox(height: 16),
          Text(
            '還沒有待辦事項',
            style: TextStyle(
              fontSize: 18,
              color: isDark ? Colors.grey[300] : Colors.grey[600],
            ),
          ),
          SizedBox(height: 8),
          Text(
            '點擊上方按鈕新增一個吧！',
            style: TextStyle(
              color: isDark ? Colors.grey[400] : Colors.grey[500],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTodoCard(Todo todo, int index, bool isRemoving) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Dismissible(
      key: Key(todo.id),
      background: Container(
        color: Colors.green,
        alignment: Alignment.centerLeft,
        padding: EdgeInsets.only(left: 20),
        child: Icon(Icons.check, color: Colors.white, size: 30),
      ),
      secondaryBackground: Container(
        color: Colors.red,
        alignment: Alignment.centerRight,
        padding: EdgeInsets.only(right: 20),
        child: Icon(Icons.delete, color: Colors.white, size: 30),
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          // 向右滑動 - 完成
          _toggleDone(index);
          return false;
        } else {
          // 向左滑動 - 刪除
          return await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text('確認刪除'),
              content: Text('確定要刪除這個待辦事項嗎？'),
              actions: [
                TextButton(
                  child: Text('取消'),
                  onPressed: () => Navigator.of(context).pop(false),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                  child: Text('刪除'),
                  onPressed: () => Navigator.of(context).pop(true),
                ),
              ],
            ),
          ) ?? false;
        }
      },
      onDismissed: (direction) {
        if (direction == DismissDirection.endToStart) {
          _removeTodoWithAnimation(index);
        }
      },
      child: AnimatedContainer(
        duration: Duration(milliseconds: 300),
        curve: Curves.easeInOut,
        margin: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Card(
          elevation: todo.isDone ? 1 : 2,
          color: isDark ? Colors.grey[800] : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: ListTile(
            contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            title: Text(
              todo.text,
              style: TextStyle(
                decoration: todo.isDone
                    ? TextDecoration.lineThrough
                    : TextDecoration.none,
                color: todo.isDone 
                    ? (isDark ? Colors.grey[500] : Colors.grey[600])
                    : null,
              ),
            ),
            subtitle: Row(
              children: [
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    todo.category,
                    style: TextStyle(fontSize: 12, color: Colors.blue[700]),
                  ),
                ),
                SizedBox(width: 8),
                Text(
                  _formatDate(todo.createdAt),
                  style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                ),
              ],
            ),
            leading: AnimatedContainer(
              duration: Duration(milliseconds: 200),
              child: Checkbox(
                value: todo.isDone,
                onChanged: (_) => _toggleDone(index),
                shape: CircleBorder(),
              ),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: Icon(Icons.edit, color: Colors.blue[400], size: 20),
                  onPressed: () => _editTodo(index),
                ),
                IconButton(
                  icon: Icon(Icons.delete, color: Colors.red[400], size: 20),
                  onPressed: () => _removeTodo(index),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.month}/${date.day}';
  }

  @override
  void dispose() {
    _controller.dispose();
    _fabAnimationController.dispose();
    super.dispose();
  }
}