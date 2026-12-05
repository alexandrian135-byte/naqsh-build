package com.abaza.naqsh;

import android.app.Activity;
import android.content.Intent;
import android.graphics.Color;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.widget.TextView;

/** Launcher. Starts the app only when the signing certificate matches; otherwise says so and stops. */
public class GuardActivity extends Activity {
    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        if (SigCheck.ok(this)) {
            Intent i = new Intent(this, MainActivity.class);
            i.addFlags(Intent.FLAG_ACTIVITY_NO_ANIMATION);
            startActivity(i);
            overridePendingTransition(0, 0);
            finish();
            return;
        }
        TextView t = new TextView(this);
        t.setText("هذه النسخة من «نقش» معدَّلة أو معاد توقيعها، لذلك لن تعمل.\nثبّت النسخة الأصلية من مصدرها.");
        t.setTextColor(Color.WHITE);
        t.setTextSize(18);
        t.setGravity(Gravity.CENTER);
        t.setPadding(48, 48, 48, 48);
        t.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        t.setBackgroundColor(Color.parseColor("#14110D"));
        setContentView(t);
    }
}
