package com.asc.gift_flow

import android.content.Context
import android.view.LayoutInflater
import android.view.View
import android.widget.Button
import android.widget.RatingBar
import android.widget.TextView
import com.google.android.gms.ads.nativead.MediaView
import com.google.android.gms.ads.nativead.NativeAd
import com.google.android.gms.ads.nativead.NativeAdView
import io.flutter.plugins.googlemobileads.NativeAdFactory

/** Vẽ `res/layout/lout_lang_native_ad.xml` cho native ad đáy màn chọn ngôn ngữ (factory `lang_native_ad`). */
class LangNativeAdFactory(private val context: Context) : NativeAdFactory {

    override fun createNativeAd(
        nativeAd: NativeAd,
        customOptions: MutableMap<String, Any>?
    ): NativeAdView {
        val adView = LayoutInflater.from(context)
            .inflate(R.layout.lout_lang_native_ad, null) as NativeAdView

        val mediaView = adView.findViewById<MediaView>(R.id.ad_media)
        val headlineView = adView.findViewById<TextView>(R.id.ad_headline)
        val bodyView = adView.findViewById<TextView>(R.id.ad_body)
        val ctaView = adView.findViewById<Button>(R.id.ad_call_to_action)
        val starsView = adView.findViewById<RatingBar>(R.id.ad_stars)
        val advertiserView = adView.findViewById<TextView>(R.id.ad_advertiser)
        val storeView = adView.findViewById<TextView>(R.id.ad_store)

        headlineView.text = nativeAd.headline
        adView.headlineView = headlineView

        mediaView.mediaContent = nativeAd.mediaContent
        adView.mediaView = mediaView

        val body = nativeAd.body
        bodyView.visibility = if (body.isNullOrEmpty()) View.GONE else View.VISIBLE
        bodyView.text = body
        adView.bodyView = bodyView

        val cta = nativeAd.callToAction
        ctaView.visibility = if (cta.isNullOrEmpty()) View.GONE else View.VISIBLE
        ctaView.text = cta
        adView.callToActionView = ctaView

        val rating = nativeAd.starRating
        if (rating != null) {
            starsView.rating = rating.toFloat()
            starsView.visibility = View.VISIBLE
        } else {
            starsView.visibility = View.GONE
        }
        adView.starRatingView = starsView

        val advertiser = nativeAd.advertiser
        advertiserView.visibility = if (advertiser.isNullOrEmpty()) View.GONE else View.VISIBLE
        advertiserView.text = advertiser
        adView.advertiserView = advertiserView

        val store = nativeAd.store
        storeView.visibility = if (store.isNullOrEmpty()) View.GONE else View.VISIBLE
        storeView.text = store
        adView.storeView = storeView

        adView.setNativeAd(nativeAd)
        return adView
    }
}
