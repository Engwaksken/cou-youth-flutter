package org.churchofuganda.youth

import android.os.Bundle
import androidx.activity.enableEdgeToEdge
import io.flutter.embedding.android.FlutterFragmentActivity

class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // Draw behind the status and navigation bars on every Android version,
        // as Android 15+ already does; the Flutter screens pad for the bars.
        enableEdgeToEdge()
        super.onCreate(savedInstanceState)
    }
}
