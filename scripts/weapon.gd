extends Node3D

signal ammo_changed(current: int, reserve: int)
signal weapon_event(message: String)

@export var magazine_capacity := 30
@export var reload_duration := 1.65
@export var fire_interval := 0.105

var ammo := 30
var reserve_ammo := 120
var is_reloading := false
var is_inspecting := false
var can_fire := true
var recoil := 0.0

func _ready() -> void:
	ammo_changed.emit(ammo, reserve_ammo)

func fire() -> void:
	if is_reloading or is_inspecting or not can_fire:
		return
	if ammo <= 0:
		weapon_event.emit("EMPTY")
		return
	ammo -= 1
	ammo_changed.emit(ammo, reserve_ammo)
	weapon_event.emit("SHOT")
	recoil = minf(recoil + 1.0, 4.0)
	var timer := get_tree().create_timer(fire_interval)
	timer.timeout.connect(func(): can_fire = true)
	can_fire = false

func reload() -> void:
	if is_reloading or ammo >= magazine_capacity or reserve_ammo <= 0:
		return
	is_reloading = true
	weapon_event.emit("RELOADING")
	var timer := get_tree().create_timer(reload_duration)
	timer.timeout.connect(_finish_reload)

func _finish_reload() -> void:
	var needed := magazine_capacity - ammo
	var loaded := mini(needed, reserve_ammo)
	ammo += loaded
	reserve_ammo -= loaded
	is_reloading = false
	ammo_changed.emit(ammo, reserve_ammo)
	weapon_event.emit("READY")

func inspect() -> void:
	if is_reloading or is_inspecting:
		return
	is_inspecting = true
	weapon_event.emit("INSPECTING")
	var timer := get_tree().create_timer(1.25)
	timer.timeout.connect(func():
		is_inspecting = false
		weapon_event.emit("READY")
	)
