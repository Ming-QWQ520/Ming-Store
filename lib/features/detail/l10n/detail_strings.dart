/// 项目详情相关文案（详情页、各 Tab 与子页面共用）。
abstract final class DetailStrings {
  static const detailTitle = '项目详情';
  static const back = '返回';
  static const retry = '重试';
  static const cancel = '取消';
  static const copied = '已复制';
  static const copyName = '复制名称';
  static const copyUrl = '复制链接';
  static const openInBrowser = '浏览器打开';
  static const user = 'User';
  static const organization = 'Organization';
  static const license = '许可证';
  static const noLicense = '无许可证';
  static const noDescription = '暂无简介';
  static const showOriginal = '原文';
  static const showTranslated = '译文';
  static const favorite = '收藏';
  static const unfavorite = '取消收藏';

  // 统计
  static const star = 'Star';
  static const watchers = 'Watch';
  static const forks = 'Fork';
  static const issues = 'Issue';

  // Tab
  static const tabReadme = 'README';
  static const tabCode = '代码';
  static const tabCommits = '提交';
  static const tabIssues = '议题';
  static const tabPulls = '拉取请求';
  static const tabActions = '操作';
  static const tabContributors = '贡献者';
  static const tabWatchers = '关注者';

  // 分支
  static const branch = '分支';
  static const branchesFailed = '分支列表加载失败';

  // README
  static const readmeMissing = '该项目没有 README';
  static const translating = '正在翻译…';
  static const translateFailed = '翻译失败，已显示原文';
  static const translationNotConfigured = '尚未配置翻译供应商，已显示原文';
  static const translationProviderMissing = '翻译供应商未配置';

  // 下载 / 更新
  static const download = '下载';
  static const update = '更新';
  static const chooseAsset = '选择要下载的文件';
  static const noRelease = '该项目没有发布版本';
  static const release = '发布版本';
  static const downloadQueued = '已加入下载队列';
  static const checksumFailed = '校验值获取失败，将不校验直接下载';
  static const releaseLoadFailed = '获取发布信息失败';
  static const updateCheckFailed = '检查更新失败';
  static const prerelease = '预发布';
  static const downloadsCount = '下载次数';

  // 议题 / 拉取请求
  static const open = 'Open';
  static const closed = 'Closed';
  static const all = '全部';
  static const openCount = 'Open 议题';
  static const closedCount = 'Closed 议题';
  static const openPulls = 'Open 拉取请求';
  static const closedPulls = 'Closed 拉取请求';
  static const viewIssues = '查看议题列表';
  static const viewPulls = '查看拉取请求列表';
  static const labelFilterHint = '按标签筛选，多个标签用逗号分隔';
  static const sortNewest = '最新';
  static const sortOldest = '最旧';
  static const sortMostCommented = '评论最多';
  static const sortRecentlyUpdated = '最近更新';
  static const sortLeastCommented = '评论最少';
  static const sortLabelCaption = '排序';
  static const noIssues = '没有符合条件的议题';
  static const noPulls = '没有符合条件的拉取请求';
  static const comments = '评论';
  static const noComments = '暂无评论';
  static const author = '作者';
  static const issueNumber = '议题';
  static const pullNumber = '拉取请求';
  static const changedFiles = '变更文件';
  static const linesAdded = '行新增';
  static const linesDeleted = '行删除';
  static const mergeable = '可合并';

  // 提交
  static const commits = '提交';
  static const viewAllCommits = '查看全部提交';
  static const noCommits = '没有提交记录';
  static const commitMessage = '提交说明';
  static const committer = '提交者';
  static const changes = '文件变更';
  static const noChanges = '没有文件变更';
  static const binaryFileHint = '二进制文件，无法显示差异';
  static const patchTooLargeHint = '差异过大，GitHub 未返回内容';
  static const changeAdded = '新增';
  static const changeModified = '修改';
  static const changeRemoved = '删除';
  static const changeRenamed = '重命名';
  static const changeCopied = '复制';
  static const changeChanged = '变更';

  // 代码
  static const noFiles = '空目录';
  static const fileTooLarge = '文件过大，无法预览';
  static const binaryFile = '二进制文件，不可预览';
  static const fileLoadFailed = '文件加载失败';
  static const downloadFile = '下载文件';
  static const rawFileUnavailable = '无法获取下载地址';
  static const folder = '目录';
  static const file = '文件';

  // Actions
  static const workflowRuns = '工作流运行';
  static const viewAllRuns = '查看全部运行记录';
  static const noRuns = '暂无工作流运行记录';
  static const runStatusSuccess = '成功';
  static const runStatusFailure = '失败';
  static const runStatusRunning = '进行中';
  static const runStatusCancelled = '已取消';
  static const runStatusSkipped = '已跳过';
  static const runStatusPending = '等待中';
  static const jobs = '任务';
  static const noJobs = '暂无任务';
  static const triggerEvent = '触发事件';
  static const duration = '时长';
  static const startedAt = '开始时间';

  // 贡献者 / 关注者
  static const contributors = '贡献者';
  static const viewMoreContributors = '查看更多贡献者';
  static const contributions = '次贡献';
  static const noContributors = '暂无贡献者';
  static const stargazers = 'Star 用户';
  static const viewStargazers = '查看 Star 用户';
  static const noStargazers = '暂无 Star 用户';
  static const loadFailed = '加载失败';
  static const loading = '加载中…';

  static String issueTitle(int number) => '#$number';

  static String contributionsOf(int count) => '$count $contributions';
}
