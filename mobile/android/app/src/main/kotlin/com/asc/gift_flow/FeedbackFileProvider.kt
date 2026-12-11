package com.asc.gift_flow

import androidx.core.content.FileProvider

/** FileProvider riêng cho ảnh đính kèm email góp ý (tránh trùng provider của plugin khác). */
class FeedbackFileProvider : FileProvider()
