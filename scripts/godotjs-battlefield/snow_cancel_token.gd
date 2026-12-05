extends RefCounted
var mutex:=Mutex.new()
var stopped:=false
func cancel()->void:
 mutex.lock();stopped=true;mutex.unlock()
func is_cancelled()->bool:
 mutex.lock();var value:=stopped;mutex.unlock();return value
