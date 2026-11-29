class_name ArmorMagnetizableComponent extends MagnetizableComponent
## 将宿主的 ZombieArmorComponent 防具作为可吸取铁器提供给磁力菇。

## 用于生成吸取外观快照的防具精灵，由实体装配时指定。
var armor_sprite: Sprite2D

func save() -> Dictionary:
    return {"armor_sprite_path": get_parent().get_path_to(armor_sprite)}

func restore(data: Dictionary) -> void:
    armor_sprite = get_parent().get_node(data["armor_sprite_path"]) as Sprite2D

## 组件启用且宿主仍有可承受伤害的防具时，允许磁力菇将其选为目标
func can_be_magnetized() -> bool:
    var armor_comp := Component.get_comp(get_parent(), ZombieArmorComponent) as ZombieArmorComponent
    return enabled and armor_comp != null and armor_comp.can_absorb_damage({})

## 调用前应先确认 can_be_magnetized()。
## 保存防具的贴图、帧、翻转、世界变换和实际绘制层级，再卸下防具且不生成掉落物。
## 返回的外观快照供磁力菇创建吸取中的铁器，不包含运动或落点配置。
func extract_for_magnet() -> Dictionary:
    var armor_comp := Component.require_comp(get_parent(), ZombieArmorComponent) as ZombieArmorComponent
    var source := armor_sprite
    var snapshot := {
        "texture": source.texture, 
        "global_transform": source.global_transform,
        "z_index": get_sprite_z_index(source),
        "centered": source.centered, 
        "offset": source.offset,
        "hframes": source.hframes, 
        "vframes": source.vframes, 
        "frame": source.frame,
        "flip_h": source.flip_h, 
        "flip_v": source.flip_v,
    }
    armor_comp.remove_armor(false)
    return snapshot
