// TIME runs even while SceneTree is paused. The film supplies a clock
// for its visible effects so that pausing and seeking hold the picture.
global uniform float town_film_time;

float film_seconds() {
	return town_film_time < 0.0 ? TIME : town_film_time;
}
