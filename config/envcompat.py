#!/usr/bin/env python3

# envcompat.py
# 环境变量的前缀表。历史上前缀曾按平台／品牌各来一套（macOS 侧 MACWAVE_、
# Linux 侧 LINUXWAVE_、合并后 SUMMERWAVE_），本分叉统一为 WINWAVE_ —— 就像
# macOS 用 macwave、Linux 用 linuxwave 一样，Windows 用 winwave。
#
# 保留这个模块与接口（apply/split/twins），是因为调用点与 shell 脚本都还按
# 「前缀表」取名字；将来若再需要兼容旧前缀，把旧的加回 PREFIXES 即可。
#
# 约束：只依赖标准库。这条路径上不允许 import 项目里别的东西（同 envvar.py）。

import os

# 唯一前缀，也是优先级最高（也只有这一位）。
PREFIXES = ("WINWAVE_",)


def split(key):
    """`WINWAVE_API_DOMAIN` → (`API_DOMAIN`, `WINWAVE_`)；不在前缀表里时返回 None。"""
    for prefix in PREFIXES:
        if key.startswith(prefix) and len(key) > len(prefix):
            return key[len(prefix):], prefix
    return None


def twins(key):
    """同一个键基名在其它前缀下的写法（不含 key 自己）。不认识的键返回空列表。"""
    parts = split(key)
    if parts is None:
        return []
    base, _prefix = parts
    return [prefix + base for prefix in PREFIXES if prefix + base != key]


def apply(environ=None):
    """把前缀表里各前缀下的同名键对齐（新的赢，旧的补齐）。返回真正被填上的新名列表。

    `environ` 可传入字典，测试用；默认是 os.environ。
    """
    environ = os.environ if environ is None else environ

    # 先按「键基名」收集每一组：{base: {prefix: value}}。拍快照再写 ——
    # 边遍历边改 os.environ 会报 "dictionary changed size during iteration"。
    groups = {}
    for key in list(environ):
        parts = split(key)
        if parts is None:
            continue
        base, prefix = parts
        value = environ.get(key) or ""
        if not value:
            continue
        groups.setdefault(base, {})[prefix] = value

    filled = []
    for base, found in groups.items():
        winner = next((found[p] for p in PREFIXES if p in found), None)
        if winner is None:
            continue
        for prefix in PREFIXES:
            name = prefix + base
            # 已经是这个值就跳过（别把「本来就一致」记成一次改动）
            if environ.get(name) == winner:
                continue
            was_set = bool(environ.get(name))
            environ[name] = winner
            # 只有新名算「这次新增的事实」；旧名是给老读者补的，不回报。
            if prefix == PREFIXES[0] and not was_set:
                filled.append(name)
    return filled


if __name__ == "__main__":
    for changed in apply():
        print(changed)
