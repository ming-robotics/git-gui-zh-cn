# SPDX-License-Identifier: GPL-2.0-or-later
# 使用 Git for Windows 自带的 tclsh.exe -encoding utf-8 tests/run.tcl。
package require Tcl 8.6
set project [file dirname [file dirname [file normalize [info script]]]]
source -encoding utf-8 [file join $project manage.tcl]

namespace eval regression {}

proc regression::expect {label actual expected} {
    if {$actual ne $expected} {
        error "$label 失败，预期 [string range $expected 0 100]，实际 [string range $actual 0 100]"
    }
}

proc regression::save {path text} {
    set ch [open $path w]
    try {
        fconfigure $ch -encoding utf-8 -translation lf
        puts -nonewline $ch $text
    } finally {close $ch}
}

proc regression::snapshot {} {
    set files {}
    foreach path [lsort [glob -nocomplain -directory $::destination *.msg]] {
        dict set files [file tail $path] [readText $path]
    }
    return $files
}

# 每种语言使用独立解释器，防止 msgcat 缓存掩盖文件缺失。
proc regression::runtime {locale messages {translated 1}} {
    set child [interp create]
    try {
        $child eval {package require msgcat}
        $child eval [list ::msgcat::mclocale $locale]
        $child eval [list ::msgcat::mcload $::destination]
        dict for {key value} $messages {
            set actual [$child eval [list ::msgcat::mc $key]]
            if {!$translated} {set value $key}
            expect "$locale / $key" $actual $value
        }
        if {$locale ne "zh_cn"} return
        foreach {key params result} {
            {Fetching %s from %s} {main origin} {正在从 origin 抓取 main}
            {Pushing %s %s to %s} {3 branches origin} {正在将 3 个分支推送到 origin}
            {%d of the %d selected files could not be deleted.} {2 10} {有 2 个文件无法删除（共选中 10 个文件）。}
            {%s ... %*i of %*i %s (%3i%%)} {更新 2 10 2 20 个文件 50} {更新… 10/20 个文件（ 50%）}
            {Are you sure you want to run %1$s on file "%2$s"?} {diff {中文 目录/[1].txt}} {确定要运行 diff 来处理文件“中文 目录/[1].txt”吗？}
        } {
            expect "动态参数 $key" [format [$child eval [list ::msgcat::mc $key]] {*}$params] $result
        }
    } finally {interp delete $child}
}

proc regression::testRollback {} {
    set before [snapshot]
    set ::regression::writes 0
    rename ::writeOne ::regression::originalWrite
    proc ::writeOne {file body} {
        if {[incr ::regression::writes] == 2} {error "模拟第二次写入失败"}
        ::regression::originalWrite $file $body
    }
    try {
        expect 写入失败 [catch {main install-all} err] 1
        expect 注入故障 $err "模拟第二次写入失败"
        expect 回滚 [snapshot] $before
    } finally {
        rename ::writeOne {}
        rename ::regression::originalWrite ::writeOne
    }
}

proc regression::run {root} {
    # 只读取本机源码。安装、修复、卸载和备份全部在临时副本上执行。
    set gitLib $::lib
    set gitEntry $::entry
    set ::home [file join $root 测试项目]
    set ::prefix [file join $root {模拟 Git 安装} ucrt64]
    set ::lib [file join $::prefix share git-gui lib]
    set ::entry [file join $::prefix libexec git-core git-gui.tcl]
    set ::destination [file join $::lib msgs]
    set src [file join $::home locale zh_cn.msg]
    file mkdir [file dirname $src] [file dirname $::entry] $::lib
    file copy -- [file join $::project locale zh_cn.msg] $src
    file copy -- $gitEntry $::entry
    foreach path [glob -directory $gitLib *.tcl] {file copy -- $path $::lib}
    set messages [parseMessages $src]

    expect 空目录检查 [main check] 2
    expect 常规安装 [main install] 0
    expect 常规文件 [dict keys [snapshot]] {zh-cn.msg zh_cn.msg}
    expect 常规检查 [main check] 0
    foreach locale {zh_cn zh-cn} {runtime $locale $messages}
    runtime c $messages 0
    # 分别覆盖回滚时移除新文件与还原旧文件两种情况。
    testRollback
    set first [file join $::destination zh_cn.msg]
    save $first "[readText $first]# 模拟已安装的旧版\n"
    testRollback
    expect 兼容安装 [main install-all] 0
    set full [snapshot]
    expect 兼容文件 [dict keys $full] {c.msg zh-cn.msg zh.msg zh_cn.msg}
    expect 兼容检查 [main check] 0
    foreach locale {zh zh_cn c} {runtime $locale $messages}
    runtime en_us $messages 0
    expect 重复安装 [main install-all] 0
    expect 内容不变 [snapshot] $full
    file delete -- [file join $::destination c.msg]
    expect 发现残缺 [main check] 2
    expect 修复 [main install-all] 0
    expect 修复后内容 [snapshot] $full

    set extra [file join $::lib future.tcl]
    save $extra {set title [mc "Future Git Gui message"]}
    expect 新增未译词条 [main check] 3
    file delete -- $extra
    set body [readText $src]
    set last [string last "::msgcat::mcset" $body]
    save $src [string range $body 0 $last-1]
    expect 末行截断 [catch {main install-all}] 1
    expect 截断后保留安装 [snapshot] $full
    save $src $body

    set clash [file join $::destination zh-cn.msg]
    save $clash "# 第三方语言包\n"
    set protected [snapshot]
    foreach mode {install uninstall} {
        expect "拒绝同名冲突 $mode" [catch {main $mode}] 1
        expect "完整保留 $mode" [snapshot] $protected
    }
    save $clash [dict get $full zh-cn.msg]
    save [file join $::destination fr.msg] "# 其他语言\n"
    expect 卸载 [main uninstall] 0
    expect 保留其他文件 [snapshot] [dict create fr.msg "# 其他语言\n"]
    puts "回归测试通过。"
}

# 用系统分配的唯一文件名建立专用目录，仅清理本轮创建的目录。
set channel [file tempfile marker]
close $channel
set root [file normalize "$marker.test"]
try {
    if {[file exists $root]} {error "临时路径已被占用。"}
    file mkdir $root
    try {
        regression::run $root
    } finally {
        if {$root eq "[file normalize $marker].test" && [file type $root] eq "directory"} {
            file delete -force -- $root
        }
    }
} finally {file delete -- $marker}
