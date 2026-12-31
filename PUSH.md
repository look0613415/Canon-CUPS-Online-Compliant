推送到 GitHub —— 三分钟步骤
==============================

本目录已经是可直接 `git init` 的仓库形态：README.md、LICENSE、.gitignore、
所有源码/PPD/许可证/文档齐备，且 .gitignore 已排除 vendor/ 下的 Canon 文件。

前提：本机装 git；装了 gh（GitHub CLI）更省事。


方式一：有 gh CLI（推荐，四条命令）
----------------------------------
  cd Z:\Canon-CUPS-Online-Compliant-gh
  git init -b main
  git add -A && git commit -m "Canon CUPS online compliant package v1.0"
  gh repo create Canon-CUPS-Online-Compliant --public --source=. --push \
     --description "Canon PIXMA/MAXIFY CUPS driver installer for Ubuntu/Debian (compliant: no proprietary binaries)"

  想建私有库就把 --public 换成 --private。


方式二：只有 git，先在网页建空仓库
----------------------------------
  1) 打开 https://github.com/new
     Repository name: Canon-CUPS-Online-Compliant
     Public / Private 自选，**不要**勾选 Add a README / .gitignore / license（避免冲突）
  2) 然后在本机执行：

  cd Z:\Canon-CUPS-Online-Compliant-gh
  git init -b main
  git add -A
  git commit -m "Canon CUPS online compliant package v1.0"
  git remote add origin git@github.com:<你的用户名>/Canon-CUPS-Online-Compliant.git
  git push -u origin main

  HTTPS 方式（没配 SSH key 时）：
  git remote add origin https://github.com/<你的用户名>/Canon-CUPS-Online-Compliant.git
  git push -u origin main        # 提示时用 Personal Access Token 当密码


提交前自查（重要）
------------------
  - git status 里**不应该**出现 vendor/ 下的 .deb 或 .tar.gz
    验证: git ls-files | grep -Ei '\.(deb|tar\.gz)$'   应为空
  - 若你之前把 Canon 文件放进了 vendor/ 且已被 add 过，先:
      git rm --cached vendor/*.deb vendor/*.tar.gz
  - 仓库大小约 17 MB（185 个 PPD 占绝大部分），正常。


推完之后建议做的两件事
----------------------
  1) 在 GitHub 仓库 Settings → 确认 License 被识别为 GPL-2.0
  2) 在 README 里把 <owner> 替换成你的用户名，让快速开始的一行命令能直接用:

     (cd Z:\Canon-CUPS-Online-Compliant-gh; \
      python -c "import io;p='README.md';s=open(p,encoding='utf-8').read();\
      open(p,'w',encoding='utf-8',newline='\n').write(s.replace('<owner>','你的用户名'))")

     或者装 git 后直接手改 README.md 里那一处链接。

备注
----
  - 不要把 vendor/ 里的 Canon deb/源码提交上去：那含 4 个闭源 .so，
    Canon EULA 第 2 条(1) 禁止再分发。.gitignore 已挡住，但请提交前看一眼。
  - 也不要把离线版那 1594 个 deb 传上来（700+ MB，且失去"在线版"的意义）。
