-- yazi 用户配置入口
-- 插件由 `ya pkg` 管理，版本锁定在 package.toml，通过 `ya pkg install` 恢复

-- git.yazi：在文件列表中以 linemode 显示 git 变更状态
require("git"):setup {
  -- git 状态标记在 linemode 中的排序权重
  order = 1500,
}
