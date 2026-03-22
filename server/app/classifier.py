from __future__ import annotations

import hashlib
from datetime import datetime


CATEGORY_RULES: list[tuple[str, tuple[str, ...]]] = [
    (
        "餐饮",
        (
            "美团",
            "饿了么",
            "肯德基",
            "麦当劳",
            "星巴克",
            "瑞幸",
            "奈雪",
            "喜茶",
            "沪上阿姨",
            "霸王茶姬",
            "蜜雪冰城",
            "外卖",
            "餐厅",
            "咖啡",
            "奶茶",
            "饭店",
            "小吃",
            "烧烤",
            "火锅",
            "早餐",
        ),
    ),
    (
        "出行",
        (
            "滴滴",
            "高德",
            "曹操出行",
            "哈啰",
            "青桔",
            "地铁",
            "公交",
            "12306",
            "携程",
            "飞猪",
            "铁路",
            "航空",
            "加油",
            "停车",
            "充电",
        ),
    ),
    (
        "购物",
        (
            "淘宝",
            "天猫",
            "京东",
            "拼多多",
            "唯品会",
            "小红书",
            "抖音商城",
            "得物",
            "山姆",
            "沃尔玛",
            "盒马",
            "永辉",
            "朴朴",
            "叮咚",
            "超市",
            "便利店",
            "百货",
        ),
    ),
    (
        "娱乐",
        (
            "腾讯视频",
            "爱奇艺",
            "优酷",
            "哔哩哔哩",
            "网易云",
            "QQ音乐",
            "猫眼",
            "淘票票",
            "剧本杀",
            "影院",
            "游戏",
            "健身",
            "KTV",
        ),
    ),
    (
        "数码",
        (
            "Apple",
            "苹果",
            "华为",
            "小米",
            "荣耀",
            "vivo",
            "OPPO",
            "一加",
            "iCloud",
            "App Store",
            "应用商店",
            "数码",
            "电脑",
            "手机",
            "配件",
        ),
    ),
    (
        "居家",
        (
            "宜家",
            "居然之家",
            "红星美凯龙",
            "家居",
            "物业",
            "保洁",
            "维修",
            "家政",
            "厨具",
            "家具",
        ),
    ),
    (
        "医疗",
        (
            "医院",
            "药房",
            "药店",
            "诊所",
            "医保",
            "体检",
            "口腔",
            "医美",
            "医药",
        ),
    ),
    (
        "教育",
        (
            "学而思",
            "新东方",
            "得到",
            "极客时间",
            "培训",
            "课程",
            "教育",
            "驾校",
            "考试",
            "报名",
            "书店",
        ),
    ),
    (
        "住房",
        (
            "房租",
            "租房",
            "链家",
            "自如",
            "泊寓",
            "水费",
            "电费",
            "燃气",
            "宽带",
            "电信",
            "移动",
            "联通",
        ),
    ),
    (
        "人情社交",
        (
            "礼物",
            "花店",
            "鲜花",
            "请客",
            "红包",
            "礼金",
            "婚礼",
            "聚会",
        ),
    ),
    (
        "宠物",
        (
            "宠物",
            "猫粮",
            "狗粮",
            "宠物医院",
            "宠物店",
            "猫砂",
        ),
    ),
]


def normalize_text(value: str | None) -> str:
    return (value or "").strip().lower()


def infer_payment_channel(package_name: str | None) -> str:
    package = normalize_text(package_name)
    if "tencent.mm" in package:
        return "微信支付"
    if "alipay" in package:
        return "支付宝"
    return "未知渠道"


def classify_merchant(merchant_name: str, original_text: str | None = None) -> str:
    merchant = normalize_text(merchant_name)
    original = normalize_text(original_text)
    candidate = f"{merchant} {original}"

    for category, keywords in CATEGORY_RULES:
        if any(keyword.lower() in candidate for keyword in keywords):
            return category
    return "其他"


def build_transaction_signature(
    source: str,
    payment_channel: str,
    merchant_name: str,
    amount: float,
    occurred_at: datetime,
) -> str:
    payload = "|".join(
        [
            source.strip(),
            payment_channel.strip(),
            merchant_name.strip(),
            f"{amount:.2f}",
            occurred_at.isoformat(),
        ]
    )
    return hashlib.sha1(payload.encode("utf-8")).hexdigest()

