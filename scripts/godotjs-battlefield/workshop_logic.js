// Keep this adapter unbundled: GodotJS editor discovery requires a named class.
const {Node}=require('godot');
const {evaluate,groundFloor}=require('res://workshop_logic_bundle.js');
exports.default=class WorkshopLogic extends Node {
 ground(json){try{return JSON.stringify(groundFloor(JSON.parse(json)));}catch(e){return 'null';}}
 query(json){return JSON.stringify(evaluate(JSON.parse(json)));}
};

