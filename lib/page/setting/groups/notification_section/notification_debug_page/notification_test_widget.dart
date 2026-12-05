// Copyright 2025 Hazuki Keatsu and contributors
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0

import 'dart:convert';
import 'package:watermeter/generated/translations.g.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:watermeter/page/public_widget/toast.dart';
import 'package:watermeter/repository/notification/notification_service.dart';
import 'package:watermeter/repository/notification/homework_reminder_service.dart';

/// 通知测试组件 - 用于调试通知功能
class NotificationTestWidget extends StatefulWidget {
  final NotificationService notificationService;
  const NotificationTestWidget({super.key, required this.notificationService});

  @override
  State<NotificationTestWidget> createState() => _NotificationTestWidgetState();
}

class _NotificationTestWidgetState extends State<NotificationTestWidget> {
  late final NotificationService _courseReminder;

  List<PendingNotificationRequest> _allNotifications = [];
  bool _isLoading = false;

  final TextEditingController _idController = TextEditingController(
    text: '99990',
  );
  final TextEditingController _titleController = TextEditingController(
    text: '测试通知标题',
  );
  final TextEditingController _bodyController = TextEditingController(
    text: '这是一条测试通知内容',
  );
  final TextEditingController _delayController = TextEditingController(
    text: '5',
  );
  final TextEditingController _payloadController = TextEditingController(
    text: '{"type": "course_reminder","className": "test","weekIndex": 9}',
  );

  @override
  void initState() {
    super.initState();
    _courseReminder = widget.notificationService;
    _setHomeworkDefaults();
    _loadNotifications();
  }

  void _setHomeworkDefaults() {
    if (_courseReminder is HomeworkReminderService) {
      _idController.text = '${HomeworkReminderService.lastId - 1}';
      _titleController.text = t.homework.debugTitle;
      _bodyController.text = t.homework.debugBody;
      _payloadController.text = 'homework_reminder';
    }
  }

  @override
  void dispose() {
    _idController.dispose();
    _titleController.dispose();
    _bodyController.dispose();
    _delayController.dispose();
    _payloadController.dispose();
    super.dispose();
  }

  Future<void> _loadNotifications() async {
    if (_isLoading || !mounted) return;
    setState(() {
      _isLoading = true;
    });

    try {
      _allNotifications = await _courseReminder.getPendingNotifications();
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) {
        showToast(context: context, msg: '加载失败: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _cancelNotification(int id) async {
    if (_isLoading || !mounted) return;
    setState(() => _isLoading = true);
    try {
      await _courseReminder.cancelNotification(id);
      if (mounted) {
        showToast(context: context, msg: '已取消通知 ID: $id');
      }
      _allNotifications = await _courseReminder.getPendingNotifications();
    } catch (e) {
      if (mounted) {
        showToast(context: context, msg: '取消失败: $e');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _cancelAll() async {
    if (_isLoading || !mounted) return;
    setState(() => _isLoading = true);
    try {
      await _courseReminder.cancelAllNotifications();
      if (mounted) {
        showToast(context: context, msg: '已清除所有通知');
      }
      _allNotifications = await _courseReminder.getPendingNotifications();
    } catch (e) {
      if (mounted) {
        showToast(context: context, msg: '取消失败: $e');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _sendTest() async {
    if (_isLoading || !mounted) return;
    setState(() => _isLoading = true);
    try {
      final now = DateTime.now();
      final homework = _courseReminder is HomeworkReminderService;
      final testId = homework ? HomeworkReminderService.lastId - 1 : 99990;

      final payload = {
        'type': 'course_reminder',
        'className': 'test',
        'weekIndex': 9,
      };

      await _courseReminder.scheduleNotification(
        id: testId,
        title: '测试通知 ',
        body: '测试\n${now.hour}:${now.minute}:${now.second}',
        scheduledTime: now.add(const Duration(seconds: 2)),
        payload: homework ? 'homework_reminder' : jsonEncode(payload),
      );

      if (mounted) {
        showToast(context: context, msg: '已安排测试通知(2秒后)');
      }
      _allNotifications = await _courseReminder.getPendingNotifications();
    } catch (e) {
      if (mounted) {
        showToast(context: context, msg: '发送失败: $e');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _createCustom() async {
    if (_isLoading || !mounted) return;
    var startedLoading = false;
    try {
      final idText = _idController.text.trim();
      if (idText.isEmpty) {
        showToast(context: context, msg: '请输入ID');
        return;
      }

      final id = int.tryParse(idText);
      if (id == null) {
        showToast(context: context, msg: 'ID必须是数字');
        return;
      }

      final title = _titleController.text.trim();
      if (title.isEmpty) {
        showToast(context: context, msg: '请输入标题');
        return;
      }

      final body = _bodyController.text.trim();
      if (body.isEmpty) {
        showToast(context: context, msg: '请输入内容');
        return;
      }

      final delay = int.tryParse(_delayController.text) ?? 5;
      final payloadText = _payloadController.text.trim();

      // 验证 payload JSON 格式（如果不为空）
      String? payload;
      if (payloadText.isNotEmpty) {
        try {
          if (!(_courseReminder is HomeworkReminderService &&
              payloadText == 'homework_reminder')) {
            jsonDecode(payloadText);
          }
          payload = payloadText;
        } catch (e) {
          if (mounted) {
            showToast(context: context, msg: 'Payload 必须是有效的 JSON 格式');
          }
          return;
        }
      }

      setState(() => _isLoading = true);
      startedLoading = true;
      await _courseReminder.scheduleNotification(
        id: id,
        title: title,
        body: body,
        scheduledTime: DateTime.now().add(Duration(seconds: delay)),
        payload: payload,
      );

      if (mounted) {
        showToast(context: context, msg: '已创建 ID:$id ($delay秒后)');
      }

      // 清空表单
      if (mounted) {
        _idController.text = '99990';
        _titleController.text = '测试通知标题';
        _bodyController.text = '这是一条测试通知内容';
        _delayController.text = '5';
        _payloadController.text =
            '{"type": "course_reminder","className": "test","weekIndex": 9}';
        _setHomeworkDefaults();
      }

      _allNotifications = await _courseReminder.getPendingNotifications();
    } catch (e) {
      if (mounted) {
        showToast(context: context, msg: '创建失败: $e');
      }
    } finally {
      if (startedLoading && mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return _isLoading
        ? const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: CircularProgressIndicator(),
            ),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 刷新按钮
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _loadNotifications,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('刷新', style: TextStyle(fontSize: 13)),
                ),
              ),
              const SizedBox(height: 8),

              // 通知统计
              Row(
                children: [
                  Expanded(
                    child: _buildStatItem(
                      '总通知数',
                      _allNotifications.length.toString(),
                      Icons.notifications,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Divider(),

              // 通知列表
              if (_allNotifications.isNotEmpty) ...[
                ..._allNotifications.map(
                  (n) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'ID: ${n.id}',
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 18,
                                ),
                                onPressed: () => _cancelNotification(n.id),
                                tooltip: '删除',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                              ),
                            ],
                          ),
                          if (n.title != null) ...[
                            const SizedBox(height: 4),
                            const Text(
                              '标题:',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              n.title!,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ],
                          if (n.body != null) ...[
                            const SizedBox(height: 4),
                            const Text(
                              '内容:',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              n.body!,
                              style: const TextStyle(fontSize: 11),
                              overflow: TextOverflow.clip,
                            ),
                          ],
                          if (n.payload != null) ...[
                            const SizedBox(height: 4),
                            const Text(
                              '载荷:',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              n.payload!,
                              style: const TextStyle(
                                fontSize: 11,
                                fontFamily: 'monospace',
                              ),
                              overflow: TextOverflow.clip,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _cancelAll,
                    icon: const Icon(Icons.delete_sweep, size: 18),
                    label: const Text('清除全部通知'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                    ),
                  ),
                ),
              ] else
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: Text(
                      '暂无通知',
                      style: TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                  ),
                ),

              const Divider(height: 24),

              // 快速测试
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  '快速测试',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey,
                  ),
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _sendTest(),
                  icon: const Icon(Icons.notifications_outlined, size: 18),
                  label: const Text('发起通知', style: TextStyle(fontSize: 13)),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  _courseReminder is HomeworkReminderService
                      ? context.t.homework.debugHint
                      : '发送测试通知（2秒后触发，ID: 99990），payLoad={"type": "course_reminder","className": "test","weekIndex": 9,}',
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ),

              const Divider(height: 24),

              // 自定义通知
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  '创建自定义通知',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey,
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _idController,
                      decoration: const InputDecoration(
                        labelText: 'ID',
                        hintText: '12345',
                        border: OutlineInputBorder(),
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                      ),
                      keyboardType: TextInputType.number,
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _delayController,
                      decoration: const InputDecoration(
                        labelText: '延迟(秒)',
                        hintText: '5',
                        border: OutlineInputBorder(),
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                      ),
                      keyboardType: TextInputType.number,
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: '标题',
                  border: OutlineInputBorder(),
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _bodyController,
                decoration: const InputDecoration(
                  labelText: '内容',
                  border: OutlineInputBorder(),
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                maxLines: 2,
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _payloadController,
                decoration: const InputDecoration(
                  labelText: 'Payload (JSON)',
                  hintText: '{"key": "value"}',
                  border: OutlineInputBorder(),
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                maxLines: 3,
                style: const TextStyle(fontSize: 13, fontFamily: 'monospace'),
              ),
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  '(可选) 必须是有效的 JSON 格式',
                  style: TextStyle(fontSize: 10, color: Colors.grey),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _createCustom,
                  icon: const Icon(Icons.add_alert, size: 18),
                  label: const Text('创建通知', style: TextStyle(fontSize: 13)),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          );
  }

  Widget _buildStatItem(
    String label,
    String value,
    IconData icon, {
    Color? color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: (color ?? Colors.grey).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color ?? Colors.grey),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                ),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: color ?? Colors.grey[800],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
