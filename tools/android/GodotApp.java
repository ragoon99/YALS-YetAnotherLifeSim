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
 * Godot 4.8's own GodotApp.java plus YALS's moving cards while the game opens (openingCards).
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

	// Android 12 and newer move the opening screen's cards by themselves. Older ones show only a
	// still, so there the same cards cover the game until its first picture.
	private ImageView openingCards;

	@Override
	public void onCreate(Bundle savedInstanceState) {
		SplashScreen splashScreen = SplashScreen.installSplashScreen(this);
		EdgeToEdge.enable(this);
		super.onCreate(savedInstanceState);

		Godot godot = getGodot();
		if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
			// Not over a game that already runs: nothing would take them away again.
			if (godot != null && godot.getRunStatus() != Godot.RunStatus.STARTED) {
				showOpeningCards();
			}
		} else if (godot != null) {
			splashScreen.setKeepOnScreenCondition(() -> godot.getRunStatus() != Godot.RunStatus.STARTED);
			splashScreen.setOnExitAnimationListener(splash ->
					splash.getView().animate().alpha(0f).setDuration(FADE_MS).withEndAction(splash::remove));
		}
	}

	private void showOpeningCards() {
		openingCards = new ImageView(this);
		openingCards.setBackgroundColor(getColor(R.color.yals_paper));
		openingCards.setScaleType(ImageView.ScaleType.CENTER);
		openingCards.setImageResource(R.drawable.yals_cards);
		addContentView(openingCards, new LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT));
		Drawable cards = openingCards.getDrawable();
		if (cards instanceof Animatable) {
			((Animatable)cards).start();
		}
	}

	private void hideOpeningCards() {
		ImageView cards = openingCards;
		openingCards = null;
		if (cards != null) {
			cards.animate().alpha(0f).setDuration(FADE_MS).withEndAction(() -> ((ViewGroup)cards.getParent()).removeView(cards));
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
		runOnUiThread(this::hideOpeningCards);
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
