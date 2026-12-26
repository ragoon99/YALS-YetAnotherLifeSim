/**************************************************************************/
/*  GodotApp.java                                                         */
/**************************************************************************/
/*                         This file is part of:                          */
/*                             GODOT ENGINE                               */
/*                        https://godotengine.org                         */
/**************************************************************************/
/* Copyright (c) 2014-present Godot Engine contributors (see AUTHORS.md). */
/* Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.                  */
/*                                                                        */
/* Permission is hereby granted, free of charge, to any person obtaining  */
/* a copy of this software and associated documentation files (the        */
/* "Software"), to deal in the Software without restriction, including    */
/* without limitation the rights to use, copy, modify, merge, publish,    */
/* distribute, sublicense, and/or sell copies of the Software, and to     */
/* permit persons to whom the Software is furnished to do so, subject to  */
/* the following conditions:                                              */
/*                                                                        */
/* The above copyright notice and this permission notice shall be         */
/* included in all copies or substantial portions of the Software.        */
/*                                                                        */
/* THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,        */
/* EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF     */
/* MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. */
/* IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY   */
/* CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT,   */
/* TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE      */
/* SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.                 */
/**************************************************************************/

package com.godot.game;

import org.godotengine.godot.Godot;
import org.godotengine.godot.GodotActivity;

import android.graphics.drawable.Animatable;
import android.graphics.drawable.Drawable;
import android.os.Build;
import android.os.Bundle;
import android.view.ViewGroup;
import android.view.ViewGroup.LayoutParams;
import android.widget.ImageView;

import androidx.activity.EdgeToEdge;
import androidx.core.splashscreen.SplashScreen;

/**
 * Godot 4.8's own GodotApp.java plus YALS's moving letters while the game opens (openingLetters).
 * tools/export_android.sh copies it over the template's.
 */
public class GodotApp extends GodotActivity {
	private final Runnable updateWindowAppearance = () -> {
		Godot godot = getGodot();
		if (godot != null) {
			godot.enableImmersiveMode(godot.isInImmersiveMode(), true);
			godot.enableEdgeToEdge(godot.isInEdgeToEdgeMode(), true);
			godot.setSystemBarsAppearance();
		}
	};

	// Long enough to cover the moment between Godot's start and its first picture.
	private static final int FADE_MS = 150;

	// Android 12 and newer move the opening screen's letters by themselves. Older ones show only a
	// still, so there the same letters cover the game until its first picture.
	private ImageView openingLetters;

	@Override
	public void onCreate(Bundle savedInstanceState) {
		SplashScreen splashScreen = SplashScreen.installSplashScreen(this);
		EdgeToEdge.enable(this);
		super.onCreate(savedInstanceState);

		Godot godot = getGodot();
		if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
			// Not over a game that already runs: nothing would take them away again.
			if (godot != null && godot.getRunStatus() != Godot.RunStatus.STARTED) {
				showOpeningLetters();
			}
		} else if (godot != null) {
			splashScreen.setKeepOnScreenCondition(() -> godot.getRunStatus() != Godot.RunStatus.STARTED);
			splashScreen.setOnExitAnimationListener(splash ->
					splash.getView().animate().alpha(0f).setDuration(FADE_MS).withEndAction(splash::remove));
		}
	}

	private void showOpeningLetters() {
		openingLetters = new ImageView(this);
		openingLetters.setBackgroundColor(getColor(R.color.yals_paper));
		openingLetters.setScaleType(ImageView.ScaleType.CENTER);
		openingLetters.setImageResource(R.drawable.yals_letters);
		addContentView(openingLetters, new LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT));
		Drawable letters = openingLetters.getDrawable();
		if (letters instanceof Animatable) {
			((Animatable)letters).start();
		}
	}

	private void hideOpeningLetters() {
		ImageView letters = openingLetters;
		openingLetters = null;
		if (letters != null) {
			letters.animate().alpha(0f).setDuration(FADE_MS).withEndAction(() -> ((ViewGroup)letters.getParent()).removeView(letters));
		}
	}

	@Override
	public void onResume() {
		super.onResume();
		updateWindowAppearance.run();
	}

	@Override
	public void onGodotMainLoopStarted() {
		super.onGodotMainLoopStarted();
		runOnUiThread(updateWindowAppearance);
		runOnUiThread(this::hideOpeningLetters);
	}

	@Override
	public void onGodotForceQuit(Godot instance) {
		if (!getPackageName().equals("com.godot.game.instrumented")) {
			// For instrumented builds, we disable force-quitting to allow the instrumented tests to complete
			// successfully, otherwise they fail when the process crashes.
			super.onGodotForceQuit(instance);
		}
	}

	@Override
	protected boolean isPiPEnabled() {
		return true;
	}
}
