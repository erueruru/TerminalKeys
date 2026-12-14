#pragma once
#import <Foundation/Foundation.h>

// " " separates successive keystrokes. The single | marks the insertion
// point, the character under Vim's cursor, or the line in view in less.
static inline NSArray<NSDictionary *> *TKLessons(BOOL zsh, NSInteger tab) {
    NSDictionary *(^row)(NSString *, NSString *, NSString *, NSString *, NSString *) =
    ^NSDictionary *(NSString *title, NSString *keys, NSString *before, NSString *after, NSString *hint) {
        return @{@"title": title, @"keys": keys, @"before": before, @"after": after, @"hint": hint};
    };
    switch (tab) {
        case 0:
            return @[
                row(@"移到行首", @"Ctrl+A", @"tail -f |/var/log/app.log", @"|tail -f /var/log/app.log", @"回到命令开头，方便补上前缀"),
                row(@"移到行尾", @"Ctrl+E", @"tail -f |/var/log/app.log", @"tail -f /var/log/app.log|", @"跳到整条命令末尾，继续追加参数"),
                zsh ? row(@"向左到词首", @"Esc b", @"echo hello world|", @"echo hello |world", @"先按 Esc 再按 b，分词受设置影响")
                    : row(@"向左到词首", @"Esc b", @"tail -f /var/log/app.log|", @"tail -f /var/log/app.|log", @"点号也分词，这次只跳过 log"),
                zsh ? row(@"下一词首", @"Esc f", @"echo |hello world", @"echo hello |world", @"先按 Esc 再按 f，跳到下一词开头")
                    : row(@"向右到词尾", @"Esc f", @"echo |hello world", @"echo hello| world", @"先按 Esc 再按 f，停在词尾"),
                zsh ? row(@"单词前的空格", @"Esc b Ctrl+B", @"echo hello world|", @"echo hello| world", @"适用于简单词和单空格，先跳词再退一格")
                    : row(@"上一空格前", @"Esc Ctrl+] 空格", @"tail -f /var/log/app.log|", @"tail -f| /var/log/app.log", @"向左查找空格，路径中的点和斜杠不影响"),
                row(@"左移一字符", @"Ctrl+B", @"echo hello |world", @"echo hello| world", @"每按一次向左移动一个字符"),
                row(@"右移一字符", @"Ctrl+F", @"echo hello| world", @"echo hello |world", @"每按一次向右移动一个字符")
            ];
        case 1:
            return @[
                zsh ? row(@"剪切整行", @"Ctrl+U", @"tail -f |app.log", @"|", @"默认会剪切光标两侧的整行内容")
                    : row(@"剪切到行首", @"Ctrl+U", @"tail -f |app.log", @"|app.log", @"只剪切光标左侧，保留右侧内容"),
                row(@"剪切到行尾", @"Ctrl+K", @"tail -f |app.log", @"tail -f |", @"保留前面的命令，剪切右侧内容"),
                row(@"剪切左侧一词", @"Ctrl+W", @"echo hello world|", @"echo hello |",
                    zsh ? @"按词向左剪切，分词受设置影响" : @"按空白分隔，整段路径可一起剪切"),
                row(@"向右剪切一词", @"Esc d", @"echo hello |world", @"echo hello |", @"先按 Esc 再按 d，剪切右侧的词"),
                row(@"粘回剪切内容", @"Ctrl+Y", @"tail -f |", @"tail -f app.log|", @"粘回最近剪切的内容，与系统剪贴板分开"),
                row(@"撤销上次编辑", @"Ctrl+_", @"echo hello|", @"echo hello world|", @"可撤销误删，常用 Ctrl+Shift+-")
            ];
        case 2:
            return @[
                row(@"上一条命令", @"Ctrl+P", @"|", @"tail -f app.log|", @"向前翻历史，调出后可继续修改"),
                row(@"下一条命令", @"Ctrl+N", @"tail -f app.log|", @"pwd|", @"向较新的历史记录移动一条"),
                row(@"反向搜索历史", @"Ctrl+R", @"|", @"(search) |", @"接着输入关键词，重复按可找更早的匹配"),
                row(@"上次的末尾参数", @"Esc .", @"less |", @"less app.log|", @"复用上一条命令的最后一个参数"),
                row(@"清屏", @"Ctrl+L", @"[output]  $ tail -f |", @"$ tail -f |", @"重绘提示符，保留正在输入的命令")
            ];
        case 3:
            return @[
                row(@"less · 末尾", @"G", @"|024  request received", @"|086  server stopped", @"按大写 G，查看文件最后一屏"),
                row(@"less · 开头", @"g", @"|024  request received", @"|001  server started", @"按小写 g，回到文件第一屏"),
                row(@"Vim · 末行", @"G", @"024  |request received", @"086  |server stopped", @"普通模式下到最后一行，再按 $ 到行尾"),
                row(@"Vim · 首行", @"g g", @"024  |request received", @"001  |server started", @"普通模式下连按两次小写 g"),
                row(@"Vim · 行尾", @"$", @"|tail -f app.log", @"tail -f app.lo|g", @"普通模式下移到本行最后一个字符"),
                row(@"Vim · 行首", @"0", @"tail -f app.lo|g", @"|tail -f app.log", @"普通模式下按数字零，移到第一列")
            ];
        default:
            return @[];
    }
}
