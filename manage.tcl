# SPDX-License-Identifier: GPL-2.0-or-later
# Git Gui 简体中文维护工具。以 Git 自带的 tclsh -encoding utf-8 运行。
package require Tcl 8.6
fconfigure stdout -encoding utf-8 -translation lf
fconfigure stderr -encoding utf-8 -translation lf
set home [file dirname [file normalize [info script]]]
set prefix [file dirname [file dirname [file normalize [info nameofexecutable]]]]
set lib [file join $prefix share git-gui lib]
set entry [file join $prefix libexec git-core git-gui.tcl]
set destination [file join $lib msgs]
set locales {zh_cn zh-cn zh c}

proc readText {path} {
    set ch [open $path r]
    try {
        fconfigure $ch -encoding utf-8 -translation auto
        return [read $ch]
    } finally {close $ch}
}

# 读取纯数据，不对词条运行 eval 或 source。
proc parseMessages {path} {
    set result {}
    set line {}
    foreach row [split [readText $path] \n] {
        if {$line eq "" && ([string trim $row] eq "" || [string index $row 0] eq "#")} continue
        append line $row "\n"
        if {![info complete $line]} continue
        if {[llength $line] != 4 || [lrange $line 0 1] ne {::msgcat::mcset zh_cn}} {
            error "文件格式错误，无法读取 [file tail $path]。"
        }
        lassign $line cmd locale key value
        if {[dict exists $result $key]} {error "重复词条：$key"}
        if {[string trim $value] eq "" || [regexp {[\x00-\x08\x0b-\x1f\ufffd]} $value]} {
            error "空译文或无效字符：$key"
        }
        dict set result $key $value
        set line {}
    }
    if {$line ne "" || [dict size $result] == 0} {error "语言包为空或不完整。"}
    return $result
}

proc generate {messages locale} {
    set body "# Git Gui zh-CN | generated for $locale | v2\n# SPDX-License-Identifier: GPL-2.0-or-later\n"
    dict for {key value} $messages {
        append body [list ::msgcat::mcset $locale $key $value] "\n"
    }
    return $body
}

# 只校验本发行版的原文集合。Git 升级后，新增原文另行报告。
proc requireBaseline {messages} {
    set keys [lsort -ascii [dict keys $messages]]
    set crc [format %08X [zlib crc32 [encoding convertto utf-8 [join $keys \0]]]]
    if {[llength $keys] != 604 || $crc ne "CDD43F18"} {
        error "源文件与发行版原文清单不符（[llength $keys] 条，校验值 $crc）。请重新完整解压。"
    }
}

proc extractKeys {} {
    global lib entry
    set paths [linsert [lsort [glob -directory $lib *.tcl]] 0 $entry]
    set keys {}
    foreach path $paths {
        set code [regsub -all {\\\n[ \t]*} [readText $path] " "]
        foreach {all raw quoted bare} [regexp -all -inline {[\[\{]mc\s+("((?:[^"\\]|\\.)*)"|([A-Za-z0-9_@:.-]+))} $code] {
            if {$bare ne ""} {
                set key $bare
            } else {
                set key [subst -nocommands -novariables $quoted]
            }
            dict set keys $key [file tail $path]
        }
        if {[file tail $path] eq "encoding.tcl"} {
            set start [string first "set encoding_groups" $code]
            if {$start < 0} {puts "编码菜单的结构有变化，请人工复核。"; continue}
            set block ""
            foreach row [split [string range $code $start end] \n] {
                append block $row \n
                if {[info complete $block]} break
            }
            foreach group [lindex $block 2] {
                if {[lindex $group 1] ne ""} {dict set keys [lindex $group 1] encoding.tcl}
                foreach sub [lrange $group 2 end] {dict set keys [lindex $sub 0] encoding.tcl}
            }
        }
    }
    if {![dict exists $keys Repository] || ![dict exists $keys {Create New Repository}]} {
        error "未能识别 Git Gui 的翻译接口。请检查安装路径和版本。"
    }
    puts "已扫描 [llength $paths] 个源文件。"
    return $keys
}

proc validate {messages} {
    set count 0
    set kept {}
    set token {%(?:[1-9]\$)?(?:\*|[0-9]+)?[sdi%]|\$[A-Z]+}
    dict for {key value} $messages {
        if {[regexp -all {\n} $key] != [regexp -all {\n} $value]} {error "换行数不符：$key"}
        if {$key eq $value} {lappend kept $key}
        set source [regexp -all -inline $token $key]
        set target [regexp -all -inline $token $value]
        if {$key eq "Fetching %s from %s"} {
            if {$target eq [list {%2$s} {%1$s}]} {set source $target}
        } elseif {$key eq "Pushing %s %s to %s"} {
            # 第 2 个参数为英语单复数单位，用中文“个分支”代替。
            set source [list {%1$s} {%3$s}]
        }
        if {$source ne $target} {error "占位符不符：$key"}
        if {[string match *%* $key]} {
            set testArgs {}
            foreach slot [regexp -all -inline {%(?:[1-9]\$)?(?:\*|[0-9]+)?[sdi%]} $key] {
                switch -exact -- $slot {
                    %% {}
                    %*i {lappend testArgs 3 13}
                    %i - %d - %3i {lappend testArgs 27}
                    default {lappend testArgs {中文目录/测试 文件.txt}}
                }
            }
            format $key {*}$testArgs
            format $value {*}$testArgs
            incr count
        } else {format $value}
    }
    puts "已检查 [dict size $messages] 条记录的格式和换行，其中 $count 条含格式参数。"
    if {[llength $kept]} {puts "保留原文：[join $kept {、}]。"}
}

proc compareKeys {keys messages} {
    set missing {}
    set older 0
    dict for {key file} $keys {
        if {![dict exists $messages $key]} {lappend missing [list $file $key]}
    }
    dict for {key value} $messages {if {![dict exists $keys $key]} {incr older}}
    set n [dict size $keys]
    puts "本机原文匹配 [expr {$n-[llength $missing]}]/$n。当前版本未使用的旧词条有 $older 条。"
    if {[llength $missing]} {
        puts "以下词条仍需补译，Git Gui 会显示对应英文。"
        foreach item $missing {puts "  [lindex $item 0]  [lindex $item 1]"}
    }
    return [llength $missing]
}

proc writeOne {file body} {
    set temp [file join [file dirname $file] ".ggzh-[pid]-[clock clicks].tmp"]
    set out [open $temp {WRONLY CREAT EXCL}]
    try {
        try {
            fconfigure $out -encoding utf-8 -translation lf
            puts -nonewline $out $body
        } finally {close $out}
        if {[readText $temp] ne $body} {error "写入验证失败：$temp"}
        file rename -force -- $temp $file
    } finally {
        if {[file exists $temp]} {file delete -- $temp}
    }
}

proc managed {locale path} {
    if {![file isfile $path] || [file type $path] ne "file"} {return 0}
    return [string match "# Git Gui zh-CN | generated for $locale | v2\n*" [readText $path]]
}

proc change {expected selected} {
    global home destination
    set changed {}
    set originals {}
    foreach locale $selected {
        set path [file join $destination $locale.msg]
        if {![catch {file lstat $path stat}]} {
            if {![managed $locale $path]} {
                error "检测到同名第三方文件或链接，未覆盖任何文件：$path"
            }
            if {[dict exists $expected $locale] && [readText $path] eq [dict get $expected $locale]} continue
            lappend originals $locale
        } elseif {![dict exists $expected $locale]} {
            continue
        }
        lappend changed $locale
    }
    if {![llength $changed]} {puts "已是目标状态，无需写入。"; return}
    file mkdir $destination
    if {[llength $originals]} {
        set backup [file join $home backups "[clock format [clock seconds] -format %Y%m%d-%H%M%S]-[pid]-[clock clicks]"]
        file mkdir $backup
        foreach locale $originals {
            file copy -- [file join $destination $locale.msg] $backup
        }
        puts "原有语言文件已备份到 [file nativename $backup]。"
    }
    set applied {}
    try {
        foreach locale $changed {
            set file [file join $destination $locale.msg]
            if {[dict exists $expected $locale]} {
                writeOne $file [dict get $expected $locale]
            } else {
                file delete -- $file
            }
            lappend applied $locale
        }
        foreach locale $changed {
            set file [file join $destination $locale.msg]
            if {[dict exists $expected $locale]} {
                if {[readText $file] ne [dict get $expected $locale]} {error "复核失败：$file"}
            } elseif {[file exists $file]} {error "文件仍存在：$file"}
        }
    } on error {msg opts} {
        foreach locale [lreverse $applied] {
            set file [file join $destination $locale.msg]
            if {[catch {
                if {$locale in $originals} {
                    file copy -force -- [file join $backup $locale.msg] $file
                } else {
                    file delete -- $file
                }
            } why]} {puts stderr "回滚 $file 失败：$why"}
        }
        return -options $opts $msg
    }
    puts "完成。请重新打开 Git Gui 查看效果。"
}

proc main {mode} {
    global home lib entry destination locales
    puts "Git Gui 简体中文维护工具\n"
    if {![file isfile $entry] || ![file isdirectory $lib]} {error "无法定位 Git Gui。请使用 Git for Windows 自带的 tclsh。"}
    puts "安装目录  [file nativename $destination]"
    if {$mode eq ""} {
        puts "\n  1   检查当前安装（只读）\n  2   安装或修复简体中文（推荐）\n  3   安装兼容版（另覆盖通用中文、C 和 C.UTF-8）\n  4   卸载本项目的语言文件\n  0   退出"
        puts -nonewline "\n请选择  "
        flush stdout
        switch -- [string trim [gets stdin]] {
            1 {set mode check}
            2 {set mode install}
            3 {set mode install-all}
            4 {set mode uninstall}
            default {return 0}
        }
    }
    if {$mode ni {check install install-all uninstall}} {
        error "用法：git-gui-zh.cmd check | install | install-all | uninstall"
    }
    set selected [lrange $locales 0 1]
    if {$mode eq "uninstall"} {
        # 没有安装兼容版时，其他语言的单独翻译不属于本项目。
        foreach locale [lrange $locales 2 end] {
            if {[managed $locale [file join $destination $locale.msg]]} {lappend selected $locale}
        }
        change {} $selected
        return 0
    }
    if {$mode eq "install-all"} {
        set selected $locales
    } elseif {$mode eq "check"} {
        foreach locale [lrange $locales 2 end] {
            if {[managed $locale [file join $destination $locale.msg]]} {set selected $locales; break}
        }
    }
    set messages [parseMessages [file join $home locale zh_cn.msg]]
    requireBaseline $messages
    validate $messages
    set missing [compareKeys [extractKeys] $messages]
    set expected {}
    foreach locale $selected {dict set expected $locale [generate $messages $locale]}
    if {$mode ne "check"} {
        change $expected $selected
        if {$mode eq "install"} {
            foreach locale [lrange $locales 2 end] {
                if {[managed $locale [file join $destination $locale.msg]]} {
                    puts "已保留现有的兼容文件。若要一并更新，请选择 3。"
                    break
                }
            }
        }
    }
    set ok 1
    foreach locale $selected {
        set path [file join $destination $locale.msg]
        if {![file exists $path]} {
            puts "  $locale.msg   未安装"
            set ok 0
        } elseif {[readText $path] ne [dict get $expected $locale]} {
            puts "  $locale.msg   与维护版有差异"
            set ok 0
        } else {
            puts "  $locale.msg   一致"
        }
    }
    if {!$ok} {
        set action [expr {[llength $selected] == 4 ? 3 : 2}]
        puts "请检查是否有同名第三方文件。可在菜单选择 $action 安装或修复。"
        return 2
    }
    if {$missing} {return 3}
    puts "检查通过。"
    return 0
}

if {[file normalize [info script]] eq [file normalize $argv0]} {
    if {[catch {main [lindex $argv 0]} code]} {
        puts stderr "操作未完成。$code"
        exit 1
    }
    exit $code
}
