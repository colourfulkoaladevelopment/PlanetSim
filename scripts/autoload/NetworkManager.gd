extends Node

signal command_executed(packet: Dictionary)

func submit_command(packet_type: String, payload: Dictionary = {}) -> void:
    var packet: Dictionary = {
        "packet_type": packet_type,
        "sender_peer_id": 1,
        "nation_id": GameState.player_nation_id,
        "execute_on_logic_tick": GameState.current_logic_tick + 1,
        "payload": payload
    }
    _execute_packet(packet)

func _execute_packet(packet: Dictionary) -> void:
    command_executed.emit(packet)
