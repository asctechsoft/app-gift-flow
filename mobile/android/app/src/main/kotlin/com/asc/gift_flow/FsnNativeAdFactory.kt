package com.asc.gift_flow

import android.content.Context
import android.graphics.RenderEffect
import android.graphics.Shader
import android.os.Build
import android.view.LayoutInflater
import android.view.View
import android.widget.Button
import android.widget.ImageView
import android.widget.RatingBar
import android.widget.TextView
import com.google.android.gms.ads.nativead.MediaView
import com.google.android.gms.ads.nativead.NativeAd
import com.google.android.gms.ads.nativead.NativeAdView
import io.flutter.plugins.googlemobileads.NativeAdFactory

/**
 * Vẽ `res/layout/lout_fsn_native_ad.xml` cho factory id [MainActivity.FSN_NATIVE_AD_FACTORY_ID]:
 * native ad toàn màn hình (màn FullScreenNativeAdScreen phía Dart). Media của quảng cáo phủ
 * kín màn hình, thẻ thông tin nằm sát đáy.
 */
class FsnNativeAdFactory(private val context: Context) : NativeAdFactory {

    override fun createNativeAd(
        nativeAd: NativeAd,
        customOptions: MutableMap<String, Any>?
    ): NativeAdView {
        val adView = LayoutInflater.from(context)
            .inflate(R.layout.lout_fsn_native_ad, null) as NativeAdView

        val backgroundView = adView.findViewById<ImageView>(R.id.ad_background_blur)
        val mediaView = adView.findViewById<MediaView>(R.id.ad_media)
        val headlineView = adView.findViewById<TextView>(R.id.ad_headline)
        val bodyView = adView.findViewById<TextView>(R.id.ad_body)
        val iconView = adView.findViewById<ImageView>(R.id.ad_icon)
        val ctaView = adView.findViewById<Button>(R.id.ad_call_to_action)
        val starsView = adView.findViewById<RatingBar>(R.id.ad_stars)
        val advertiserView = adView.findViewById<TextView>(R.id.ad_advertiser)
        val storeView = adView.findViewById<TextView>(R.id.ad_store)

        // Lớp nền: ảnh chính của quảng cáo làm mờ, để phần letterbox của media không trơ màu nền.
        val mainImage = nativeAd.images.firstOrNull()?.drawable
        if (mainImage != null) {
            backgroundView.setImageDrawable(mainImage)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                backgroundView.setRenderEffect(
                    RenderEffect.createBlurEffect(60f, 60f, Shader.TileMode.CLAMP)
                )
            }
        }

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

        val icon = nativeAd.icon
        if (icon != null) {
            iconView.setImageDrawable(icon.drawable)
            iconView.visibility = View.VISIBLE
        } else {
            iconView.visibility = View.GONE
        }
        adView.iconView = iconView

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
