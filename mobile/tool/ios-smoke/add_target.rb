# Add the offline UI test to the disposable CI checkout after packaging the IPA.
require "xcodeproj"

project_path = "ios/Runner.xcodeproj"
project = Xcodeproj::Project.open(project_path)
app = project.targets.find { |target| target.name == "Runner" }
tests = project.new_target(:ui_test_bundle, "NavigationUITests", :ios, "15.0")
tests.add_dependency(app)
tests.add_file_references([project.main_group.new_file("../tool/ios-smoke/NavigationTests.swift")])
tests.build_configurations.each do |config|
  config.build_settings.merge!({
    "PRODUCT_NAME" => "NavigationUITests", "EXECUTABLE_NAME" => "NavigationUITests",
    "PRODUCT_MODULE_NAME" => "NavigationUITests",
    "PRODUCT_BUNDLE_IDENTIFIER" => "am.sure.mobile.navigationtests",
    "GENERATE_INFOPLIST_FILE" => "YES", "SWIFT_VERSION" => "5.0",
    "TEST_TARGET_NAME" => "Runner", "SUPPORTED_PLATFORMS" => "iphonesimulator",
    "TARGETED_DEVICE_FAMILY" => "1,2"
  })
end
project.save
scheme = Xcodeproj::XCScheme.new
scheme.add_build_target(app)
scheme.add_test_target(tests)
scheme.set_launch_target(app)
scheme.save_as(project_path, "SureNavigation", true)
