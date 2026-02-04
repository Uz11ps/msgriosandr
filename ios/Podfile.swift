# Podfile для нативного Swift проекта
platform :ios, '15.0'
use_frameworks!

target 'Runner' do
  # Socket.IO для real-time коммуникации
  pod 'Socket.IO-Client-Swift', '~> 16.0'
  
  # Firebase
  pod 'FirebaseCore'
  pod 'FirebaseAuth'
  pod 'FirebaseMessaging'
  
  # Agora RTC для видеозвонков
  pod 'AgoraRtcEngine_iOS', '~> 4.0'
  
  # Дополнительные утилиты
  pod 'Kingfisher', '~> 7.0' # Для загрузки изображений
  
  target 'RunnerTests' do
    inherit! :search_paths
  end
end

post_install do |installer|
  installer.pods_project.targets.each do |target|
    target.build_configurations.each do |config|
      config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '15.0'
      config.build_settings['SWIFT_VERSION'] = '5.0'
    end
  end
end
