/* global __T5_RELEASE__ */

export const RELEASE = typeof __T5_RELEASE__ !== 'undefined'
  ? __T5_RELEASE__
  : {
      version: '1.13.1',
      releaseDate: '2026.12.01',
      windowsFile: 't5-setup-1.13.1-x64.exe',
      portableFile: 't5-windows-release-portable.zip',
      apkFile: 't5-plan-android-release-test.apk',
      windowsSize: '13.1 MB',
      portableSize: '16.0 MB',
      apkSize: '74.5 MB',
      windowsSigned: true,
    }

export const FEATURES = [
  ['01', '离线优先', '所有记录先写入本地 SQLite，没有网络也能照常使用。同步在后台安静发生，失败可恢复。'],
  ['02', '每天五件事', '主动选择今天最重要的五项重点。候选池不会制造红点焦虑，只在你需要时出现。'],
  ['03', '多端同步', 'Windows 与 Android 共用同一套数据模型，操作幂等、版本检查、冲突保留。'],
  ['04', 'AI 复盘', '服务端 AI 助手生成日报、周报与提问建议；密钥加密保存，结果显式采纳。'],
]

export const STEPS = [
  ['01', '快速记录', '随手写下想法，不打断当前工作。'],
  ['02', '聚焦五件', '从候选池里主动选择今天真正重要的五件事。'],
  ['03', '集中处理', '固定时间处理任务，而不是被通知牵着走。'],
  ['04', '认真回顾', '记录关键判断，回看 AI 参与方式与结果。'],
]

export const DOWNLOADS = [
  {
    name: 'Windows 安装包',
    file: RELEASE.windowsFile,
    url: `/downloads/${RELEASE.windowsFile}`,
    meta: `Windows 10 1809+ · x64 · ${RELEASE.windowsSize}`,
    note: RELEASE.windowsSigned
      ? '推荐。免管理员权限，含 app-local VC++ 运行库。使用自签名测试证书，SmartScreen 可能提示未知发布者。'
      : '推荐。免管理员权限，含 app-local VC++ 运行库。测试构建未签名，SmartScreen 可能提示未知发布者。',
    primary: true,
  },
  {
    name: 'Android APK',
    file: RELEASE.apkFile,
    url: `/downloads/${RELEASE.apkFile}`,
    meta: `Android 8.0+ · ARM64 · ${RELEASE.apkSize}`,
    note: '独立自签名发布包。安装前需允许“安装未知应用”，不会静默安装。下载后请用 SHA-256 校验文件。',
  },
  {
    name: 'Windows 便携版',
    file: RELEASE.portableFile,
    url: `/downloads/${RELEASE.portableFile}`,
    meta: `Windows x64 · ZIP · ${RELEASE.portableSize}`,
    note: '解压后直接运行，不写开始菜单、不创建卸载器。',
  },
]

export const POSTS = [
  {
    date: '2026.11.30',
    tag: '设计',
    title: '为什么是五件事，而不是无限清单',
    excerpt: '限制不是束缚，而是把注意力从“还能做什么”拉回“什么最重要”。',
    body: [
      '待办清单最大的问题不是不够长，而是太长。长度会制造一种虚假的安全感：好像写下来就等于做完了。',
      '把今天压缩到五件事，会强迫你面对取舍。取舍带来的不是焦虑，而是清晰。',
      '剩下的任务不是消失，它们只是被放在正确的位置：以后。',
    ],
  },
  {
    date: '2026.10.28',
    tag: '架构',
    title: '本地优先同步系统的边界',
    excerpt: '断网也能记录，恢复后自动合并。同步不应该是使用应用的前提。',
    body: [
      'T5 的第一原则是本地优先：所有输入先落到本地 SQLite，网络只是同步通道。',
      '每次操作都有操作 ID、基础版本和服务端单调 change_seq。重复提交幂等，冲突会保留而不是静默覆盖。',
      '系统允许出错，但必须能够回来。',
    ],
  },
  {
    date: '2026.09.12',
    tag: '方法',
    title: '把判断留下来，而不只是留下完成记录',
    excerpt: '真正值得复盘的不是做了多少，而是为什么这样选择。',
    body: [
      '任务完成后很快就失去意义。真正有长期价值的是当时的判断、犹豫和取舍。',
      'T5 的每日复盘保留三个决策位和一个未解问题，并记录 AI 参与方式与后续回看。',
      '这让人不仅知道做了什么，也知道自己是如何做决定的。',
    ],
  },
]
