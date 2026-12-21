# SuiteCRM 8.10.2：低权 GraphQL 创建 `is_admin=1` 员工（Users 路径已加固）

**Author:** Zer0Breach  
**Product:** SuiteCRM-Core **8.10.2**（`registry.suitecrm.com/suitecrm/suitecrm-cvelab:8.10.2` 或官方 8.10.2 Lab）  
**Disclosure:** 已提交协调披露渠道；本文仅用于授权实验环境复现。

## 摘要

任意**已登录低权限**用户可通过 `POST /api/graphql` 的 `saveRecord`，对模块 **`employees`** 传入 `is_admin: true`，在 `users` 表中创建 **管理员标记** 账户。同版本对模块 **`users`** 的同类请求返回 **Not authorized**（`UsersSaveValidator` / 8.10.2 加固未同步到 Employee 路径）。

这不是未认证漏洞，但一旦发生可导致 **CRM 全站接管**（读全库、改配置、安装模块等）。

## 影响

| 项 | 说明 |
|----|------|
| **攻击者** | 任意有效低权账号（如 `auditor8`） |
| **入口** | GraphQL `saveRecord` · `module: "employees"` |
| **结果** | 新用户 `users.is_admin = 1` |
| **对照** | `module: "users"` + `is_admin: true` → **拒绝** |

## 根因（概念）

1. Legacy UI `Employees/Save.php` 限制非管理员创建员工，但 **GraphQL `RecordHandler` 不经过该路径**。
2. `Employee::hasSaveAccess()` 对新建记录返回 **true**。
3. `Employee::setIsAdmin()` 在新建时仍保留请求中的 `is_admin`；**User** 实体在 8.10.2 已将新建默认改为非管理员，**Employee 未对齐**。

## 复现思路（授权 Lab）

1. 启动 SuiteCRM **8.10.2**，准备低权账号。
2. Symfony 登录取得会话与 `X-XSRF-TOKEN`。
3. 发送 GraphQL mutation（见 `poc/poc-graphql-employees-admin.sh`）。
4. 在数据库验证：`SELECT is_admin FROM users WHERE user_name='<new>'` → **1**。
5. **对照**：同会话对 `users` 模块 `saveRecord` + `is_admin: true` → GraphQL 错误 **Not authorized**。

## PoC

```bash
cd poc
export SUITECRM_BASE=http://localhost:8104   # 你的 Lab URL
export LOW_USER=auditor8
export LOW_PASS='Auditor@1234567890!'
./poc-graphql-employees-admin.sh
```

成功时输出 `graphql is_admin= True` 及 `db is_admin=1`（若设置 `VERIFY_DB=1` 且可访问 Lab 数据库）。

## 与其它研究的关系

- **单点提权（本文）** — 仅 GraphQL Employee 创建管理员行。
- **链式 RCE 演示** — [suitecrm8-chained-rce-writeup](https://github.com/Zer0Breach/suitecrm8-chained-rce-writeup)（GraphQL + Module Loader + 未认证 entryPoint；链条边界见该仓库）。

## 参考

- [SuiteCRM](https://github.com/salesagility/SuiteCRM-Core)
- 协调披露跟踪（VulnCheck 等）以厂商公告为准。

## 声明

仅限**自有或书面授权**环境测试。