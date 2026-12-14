#!/usr/bin/env python3
"""Genera datos, botín y escenas de los enemigos de v0.48 (prompt de combate).

    python3 tools/enemies/make_beasts.py

Lobo de ceniza, Escarabajo acorazado, Champiñón saltarín y Espectro de raíz.
Los ataques están en scripts/enemies/beast_ai.gd (kit_attacks); aquí, la vida,
el cuerpo y la recompensa. `base_level`: nivel para el que se ajustaron (EnemyScaling).
"""
import os

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")

BEASTS = [
    # id, nombre, kit, forma, vida, nivel, radio, barra, empuje, escala, vel, aggro, daño, gatillo, golpe, xp, cuerpo, acento, oro, materiales, colisión (radio, alto)
    dict(id="ash_wolf", name="Lobo de ceniza", kit=0, shape=0, hp=34, lvl=3, radius=0.5, bar=1.3, kb=1.0, scale=1.0, speed=4.3, aggro=13.0,
         dmg=13, trigger=6.5, knock=6.0, xp=26, body=(0.45, 0.42, 0.46), accent=(1.0, 0.52, 0.2), gold=(3, 7),
         mats=[("wild_fragment", 0.25, 1, 1), ("iron_ore", 0.12, 1, 1)], col=(0.45, 1.0)),
    dict(id="armored_beetle", name="Escarabajo acorazado", kit=1, shape=1, hp=120, lvl=4, radius=0.85, bar=1.65, kb=0.3, scale=1.0, speed=1.7, aggro=11.0,
         dmg=18, trigger=9.0, knock=9.0, xp=55, body=(0.55, 0.38, 0.2), accent=(0.95, 0.75, 0.3), gold=(6, 12),
         mats=[("iron_ore", 0.45, 1, 2), ("wild_fragment", 0.15, 1, 1)], col=(0.8, 1.2)),
    dict(id="hop_shroom", name="Champiñón saltarín", kit=2, shape=2, hp=26, lvl=3, radius=0.42, bar=1.25, kb=1.2, scale=1.0, speed=3.1, aggro=11.0,
         dmg=11, trigger=7.0, knock=5.0, xp=20, body=(0.95, 0.5, 0.18), accent=(0.98, 0.9, 0.75), gold=(2, 6),
         mats=[("spore_dust", 0.5, 1, 2)], col=(0.38, 1.0)),
    dict(id="root_wraith", name="Espectro de raíz", kit=3, shape=3, hp=58, lvl=4, radius=0.55, bar=2.15, kb=0.5, scale=1.0, speed=2.4, aggro=12.0,
         dmg=15, trigger=8.0, knock=7.0, xp=38, body=(0.42, 0.32, 0.22), accent=(0.55, 1.0, 0.45), gold=(4, 9),
         mats=[("wild_fragment", 0.35, 1, 1), ("spore_dust", 0.2, 1, 1)], col=(0.5, 1.9)),
]


def color(c):
    return "Color(%s, %s, %s, 1)" % c


def write(path, text):
    full = os.path.join(ROOT, path)
    with open(full, "w") as f:
        f.write(text)
    print("escrito", path)


for b in BEASTS:
    mats = ", ".join('{\n"chance": %s,\n"id": &"%s",\n"max": %d,\n"min": %d\n}' % (ch, mid, mx, mn) for mid, ch, mn, mx in b["mats"])
    write("resources/economy/loot/%s.tres" % b["id"], f'''[gd_resource type="Resource" script_class="LootTable" format=3]

[ext_resource type="Script" path="res://scripts/economy/loot_table.gd" id="1_loot"]

[resource]
script = ExtResource("1_loot")
gold_min = {b["gold"][0]}
gold_max = {b["gold"][1]}
materials = Array[Dictionary]([{mats}])
gear_chance = 0.08
quality_weights = PackedFloat32Array(70, 24, 5, 1, 0, 0)
''')
    write("resources/enemies/%s.tres" % b["id"], f'''[gd_resource type="Resource" script_class="EnemyData" format=3]

[ext_resource type="Script" path="res://scripts/enemies/enemy_data.gd" id="1_data"]
[ext_resource type="Resource" path="res://resources/economy/loot/{b["id"]}.tres" id="2_loot"]

[resource]
script = ExtResource("1_data")
id = &"{b["id"]}"
display_name = "{b["name"]}"
max_health = {b["hp"]}
base_level = {b["lvl"]}
body_radius = {b["radius"]}
bar_height = {b["bar"]}
knockback_scale = {b["kb"]}
model_scale = {b["scale"]}
move_speed = {b["speed"]}
aggro_range = {b["aggro"]}
attack_damage = {b["dmg"]}
attack_trigger_range = {b["trigger"]}
attack_knockback = {b["knock"]}
xp_reward = {b["xp"]}
loot = ExtResource("2_loot")
body_color = {color(b["body"])}
accent_color = {color(b["accent"])}
''')
    r, h = b["col"]
    write("scenes/enemies/%s.tscn" % b["id"], f'''[gd_scene format=3]

[ext_resource type="Script" path="res://scripts/enemies/enemy.gd" id="1_enemy"]
[ext_resource type="Resource" path="res://resources/enemies/{b["id"]}.tres" id="2_data"]
[ext_resource type="Script" path="res://scripts/visuals/beast_model.gd" id="3_model"]
[ext_resource type="Script" path="res://scripts/core/health_component.gd" id="4_health"]
[ext_resource type="Script" path="res://scripts/enemies/beast_ai.gd" id="5_ai"]
[ext_resource type="Script" path="res://scripts/enemies/beast_animator.gd" id="6_animator"]

[sub_resource type="CylinderShape3D" id="CylinderShape3D_body"]
height = {h}
radius = {r}

[node name="{b["id"].title().replace("_", "")}" type="CharacterBody3D"]
collision_layer = 4
collision_mask = 7
motion_mode = 1
script = ExtResource("1_enemy")
data = ExtResource("2_data")

[node name="CollisionShape3D" type="CollisionShape3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, {h / 2}, 0)
shape = SubResource("CylinderShape3D_body")

[node name="Model" type="Node3D" parent="."]
script = ExtResource("3_model")
shape = {b["shape"]}

[node name="Health" type="Node" parent="."]
script = ExtResource("4_health")

[node name="AI" type="Node" parent="."]
script = ExtResource("5_ai")
kit = {b["kit"]}

[node name="Animator" type="Node" parent="."]
script = ExtResource("6_animator")
''')
