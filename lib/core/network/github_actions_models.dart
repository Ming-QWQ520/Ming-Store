part of 'github_models.dart';

/// Actions 工作流运行记录。
class WorkflowRun {
  const WorkflowRun({
    required this.id,
    required this.name,
    required this.workflowId,
    required this.status,
    required this.conclusion,
    required this.headBranch,
    required this.event,
    required this.createdAt,
    required this.updatedAt,
    required this.runStartedAt,
    required this.htmlUrl,
    required this.displayTitle,
    required this.actor,
  });

  factory WorkflowRun.fromJson(Map<String, Object?> json) {
    final actor = _at(json, 'actor');
    return WorkflowRun(
      id: _int(_at(json, 'id')),
      name: _str(_at(json, 'name')),
      workflowId: _int(_at(json, 'workflow_id')),
      status: _str(_at(json, 'status')),
      conclusion: _str(_at(json, 'conclusion')),
      headBranch: _str(_at(json, 'head_branch')),
      event: _str(_at(json, 'event')),
      createdAt: _date(_at(json, 'created_at')),
      updatedAt: _date(_at(json, 'updated_at')),
      runStartedAt: _date(_at(json, 'run_started_at')),
      htmlUrl: _str(_at(json, 'html_url')),
      displayTitle: _str(_at(json, 'display_title')),
      actor: actor == null ? GitHubUser.empty() : GitHubUser.fromJson(_map(actor)),
    );
  }

  final int id;
  final String name;
  final int workflowId;

  /// `queued` / `in_progress` / `completed` / `waiting` / `requested` / `pending`。
  final String status;

  /// `success` / `failure` / `cancelled` / `skipped` / `timed_out` / `neutral` / ``（未完成）。
  final String conclusion;
  final String headBranch;
  final String event;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? runStartedAt;
  final String htmlUrl;
  final String displayTitle;
  final GitHubUser actor;

  bool get isCompleted => status == 'completed';
  bool get isSuccess => isCompleted && conclusion == 'success';
  bool get isFailure =>
      isCompleted && (conclusion == 'failure' || conclusion == 'timed_out');
  bool get isRunning => !isCompleted;

  /// 运行时长：优先 started→updated，缺失时退回 created→updated。
  Duration? get duration {
    final start = runStartedAt ?? createdAt;
    final end = updatedAt;
    if (start == null || end == null) return null;
    final d = end.difference(start);
    return d.isNegative ? null : d;
  }
}

/// Actions 运行中的单个 Job。
class WorkflowJob {
  const WorkflowJob({
    required this.id,
    required this.name,
    required this.status,
    required this.conclusion,
    required this.startedAt,
    required this.completedAt,
    required this.htmlUrl,
    required this.runId,
  });

  factory WorkflowJob.fromJson(Map<String, Object?> json) => WorkflowJob(
    id: _int(_at(json, 'id')),
    name: _str(_at(json, 'name')),
    status: _str(_at(json, 'status')),
    conclusion: _str(_at(json, 'conclusion')),
    startedAt: _date(_at(json, 'started_at')),
    completedAt: _date(_at(json, 'completed_at')),
    htmlUrl: _str(_at(json, 'html_url')),
    runId: _int(_at(json, 'run_id')),
  );

  final int id;
  final String name;
  final String status;
  final String conclusion;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final String htmlUrl;
  final int runId;
}
