import SwiftUI

extension OneTapeAppearance.DoodleStyle {
    var customizationTitle: String {
        OneTapeDoodleCatalog.title(for: self)
    }

    var customizationThumbnailAsset: String {
        OneTapeDoodleCatalog.thumbnailAsset(for: self)
    }
}

extension OneTapeAppearance.BodyStyle {
    var customizationTitle: String {
        switch self {
        case .black: "黑色"
        case .graphite: "石墨"
        case .adaptive: "随曲配色"
        case .cover: "封面"
        }
    }

    var customizationThumbnailAsset: String {
        switch self {
        case .black: "OneTapeBodyBlackThumb"
        case .graphite: "OneTapeBodyGraphiteThumb"
        case .adaptive: "OneTapeBodyColourThumb"
        case .cover: "OneTapeBodyCoverThumb"
        }
    }
}

extension OneTapeAppearance.BodyColor {
    var customizationTitle: String {
        switch self {
        case .black: "黑色"
        case .navy: "藏蓝"
        case .green: "绿色"
        case .slate: "板岩灰"
        case .dove: "鸽灰"
        case .cognac: "干邑棕"
        case .white: "白色"
        case .garden: "花园"
        }
    }

}

extension OneTapeAppearance.ScreenStyle {
    var customizationTitle: String {
        switch self {
        case .lcd: "读数"
        case .fluid: "流体"
        case .oscilloscope: "精密示波"
        case .sand: "沙粒"
        case .dunes: "声波山脊"
        case .meters: "指针表头"
        case .water: "水面"
        case .iron: "铁屑"
        case .name: "卡带内页"
        case .cover: "封面"
        case .fox: "狐狸"
        case .ink: "墨滴"
        case .smoke: "烟雾"
        case .growth: "生长"
        case .harmonograph: "谐振摆"
        case .waterfall: "建筑频谱"
        case .rain: "雨窗"
        case .trails: "轨迹"
        case .lyrics: "像素歌词"
        case .listener: "眼镜少女"
        case .cat: "像素黑猫"
        }
    }

    var customizationDescription: String {
        switch self {
        case .lcd: "原版浅灰反射像素屏，显示曲目、时间、歌名与艺人。轻点播放器屏幕即可切换。"
        case .meters: "黑曜石玻璃上的经典模拟 VU 指针表头，随真实音量阻尼摆动，过载区间泛起信号橙微光。"
        case .waterfall: "24 段精密暗底频谱矩阵与重力缓落橙色峰值帽，静音时呈现静谧工业网格。"
        case .dunes: "九道纯墨暗底等高线随真实频段层叠起伏，前后遮挡勾勒极简声学地形。"
        case .oscilloscope: "实验室暗底余辉示波器与微刻十字标尺，以丝滑样条与余辉轨迹描绘真实波形。"
        case .name: "微型黑底磁带内页海报：高对比衬线/宋体排版、转动卷轴徽章与实时声学进度轨。"
        case .fluid: "黑曜石磁流体雕塑，随低音起伏。"
        case .sand: "克拉尼声学驻波图案。"
        case .water: "单色反光水面波纹。"
        case .iron: "磁感线铁屑阵列。"
        case .cover: "当前专辑封面点画。"
        case .fox: "随音乐律动与打盹的角色。"
        case .ink: "静水中的水墨晕染。"
        case .smoke: "袅袅升起的单色墨烟。"
        case .growth: "图灵反应扩散浮雕。"
        case .harmonograph: "双摆机械螺旋曲线。"
        case .rain: "雨滴滑过烟青色玻璃。"
        case .trails: "细金光线轨迹余辉。"
        case .lyrics: "浅灰反射像素屏，采用读数同款像素字体与点阵进度框，随播放进度平滑滚动歌词。"
        case .listener: "浅灰反射液晶平涂插画少女，随真实低频鼓点律动，暂停睁眼眨眼，双击屏幕轻唤回应。"
        case .cat: "浅灰反射 1-bit 复古点阵黑猫，蹲在卡带顶端踩点轻晃，暂停静候打盹，双击摸头冒爱心。"
        }
    }

}
