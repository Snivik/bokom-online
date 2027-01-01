shader_type spatial;
render_mode cull_disabled;
// Casts the shadow of a street car: its far mesh, a little thinner than the car, or the car would lie in its own shadow.

void vertex() {
	VERTEX -= NORMAL * 0.045;
}
