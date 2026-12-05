// Keep this adapter unbundled: GodotJS editor discovery requires a named class.
const {Node}=require('godot');
const {evaluate}=require('res://workshop_logic_bundle.js');
exports.default=class WorkshopLogic extends Node {
 query(json){return JSON.stringify(evaluate(JSON.parse(json)));}
};

