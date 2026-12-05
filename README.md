# 个股三维打分

业绩兑现度、逻辑、情绪各打 1–9 分（1–3 差，4–6 一般，7–9 好），加权平均分决定仓位；可设目标市值和下跌空间，自动算赔率。打开链接的人都能查看和录入，不需要登录。

## 组成

| 部分 | 用什么 | 说明 |
|---|---|---|
| 网页 | GitHub Pages | `index.html`，单文件，无需构建 |
| 共享数据 | Supabase 免费数据库 | 表 `recs`（打分记录）、`targets`（目标市值）、`config`（权重与仓位规则）；建表脚本 `setup.sql` |
| 实时行情 | 腾讯行情接口 | 浏览器直接读取 `qt.gtimg.cn`（现价、总市值）和 `web.ifzq.gtimg.cn`（前复权日线） |
| 股票搜索 | `stocks.json` | 全部 A 股的代码、名称、拼音首字母，用于输入时匹配 |
| 备份 | GitHub Actions | `.github/workflows/backup.yml`，每天北京时间 17:17 把三张表导出到 `backup/日期.json` |

## 权限

- 打分记录、目标市值：任何人都能查看、新增、修改、删除（不需要登录）。误删可从 `backup/` 里的备份恢复。
- 权重与仓位规则：任何人都能看，修改需要管理口令（在 `setup.sql` 最后一段设置，数据库里只存加密后的值）。

## 修改管理口令

在 Supabase 的 SQL Editor 里运行：

```sql
update public.admin_secret set pass_hash = extensions.crypt('新口令', extensions.gen_salt('bf')) where id = 1;
```

## 注意

- Supabase 免费项目 7 天没有任何访问会被暂停；每日备份会访问一次数据库，正常情况下不会暂停。若被暂停，登录 Supabase 后台点 Restore 即可。
- 行情来自腾讯公开接口，只覆盖沪深北 A 股；港股、美股可以手动填写市值，但不跟踪股价。
