// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'recommendation_dto.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$MockRecommendationAnalysisDto {

 String get intent; String get summary;@JsonKey(name: 'is_mock') bool get isMock;
/// Create a copy of MockRecommendationAnalysisDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MockRecommendationAnalysisDtoCopyWith<MockRecommendationAnalysisDto> get copyWith => _$MockRecommendationAnalysisDtoCopyWithImpl<MockRecommendationAnalysisDto>(this as MockRecommendationAnalysisDto, _$identity);

  /// Serializes this MockRecommendationAnalysisDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MockRecommendationAnalysisDto&&(identical(other.intent, intent) || other.intent == intent)&&(identical(other.summary, summary) || other.summary == summary)&&(identical(other.isMock, isMock) || other.isMock == isMock));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,intent,summary,isMock);

@override
String toString() {
  return 'MockRecommendationAnalysisDto(intent: $intent, summary: $summary, isMock: $isMock)';
}


}

/// @nodoc
abstract mixin class $MockRecommendationAnalysisDtoCopyWith<$Res>  {
  factory $MockRecommendationAnalysisDtoCopyWith(MockRecommendationAnalysisDto value, $Res Function(MockRecommendationAnalysisDto) _then) = _$MockRecommendationAnalysisDtoCopyWithImpl;
@useResult
$Res call({
 String intent, String summary,@JsonKey(name: 'is_mock') bool isMock
});




}
/// @nodoc
class _$MockRecommendationAnalysisDtoCopyWithImpl<$Res>
    implements $MockRecommendationAnalysisDtoCopyWith<$Res> {
  _$MockRecommendationAnalysisDtoCopyWithImpl(this._self, this._then);

  final MockRecommendationAnalysisDto _self;
  final $Res Function(MockRecommendationAnalysisDto) _then;

/// Create a copy of MockRecommendationAnalysisDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? intent = null,Object? summary = null,Object? isMock = null,}) {
  return _then(_self.copyWith(
intent: null == intent ? _self.intent : intent // ignore: cast_nullable_to_non_nullable
as String,summary: null == summary ? _self.summary : summary // ignore: cast_nullable_to_non_nullable
as String,isMock: null == isMock ? _self.isMock : isMock // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [MockRecommendationAnalysisDto].
extension MockRecommendationAnalysisDtoPatterns on MockRecommendationAnalysisDto {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MockRecommendationAnalysisDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MockRecommendationAnalysisDto() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MockRecommendationAnalysisDto value)  $default,){
final _that = this;
switch (_that) {
case _MockRecommendationAnalysisDto():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MockRecommendationAnalysisDto value)?  $default,){
final _that = this;
switch (_that) {
case _MockRecommendationAnalysisDto() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String intent,  String summary, @JsonKey(name: 'is_mock')  bool isMock)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MockRecommendationAnalysisDto() when $default != null:
return $default(_that.intent,_that.summary,_that.isMock);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String intent,  String summary, @JsonKey(name: 'is_mock')  bool isMock)  $default,) {final _that = this;
switch (_that) {
case _MockRecommendationAnalysisDto():
return $default(_that.intent,_that.summary,_that.isMock);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String intent,  String summary, @JsonKey(name: 'is_mock')  bool isMock)?  $default,) {final _that = this;
switch (_that) {
case _MockRecommendationAnalysisDto() when $default != null:
return $default(_that.intent,_that.summary,_that.isMock);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _MockRecommendationAnalysisDto extends MockRecommendationAnalysisDto {
  const _MockRecommendationAnalysisDto({this.intent = '', this.summary = '', @JsonKey(name: 'is_mock') this.isMock = false}): super._();
  factory _MockRecommendationAnalysisDto.fromJson(Map<String, dynamic> json) => _$MockRecommendationAnalysisDtoFromJson(json);

@override@JsonKey() final  String intent;
@override@JsonKey() final  String summary;
@override@JsonKey(name: 'is_mock') final  bool isMock;

/// Create a copy of MockRecommendationAnalysisDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MockRecommendationAnalysisDtoCopyWith<_MockRecommendationAnalysisDto> get copyWith => __$MockRecommendationAnalysisDtoCopyWithImpl<_MockRecommendationAnalysisDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$MockRecommendationAnalysisDtoToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _MockRecommendationAnalysisDto&&(identical(other.intent, intent) || other.intent == intent)&&(identical(other.summary, summary) || other.summary == summary)&&(identical(other.isMock, isMock) || other.isMock == isMock));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,intent,summary,isMock);

@override
String toString() {
  return 'MockRecommendationAnalysisDto(intent: $intent, summary: $summary, isMock: $isMock)';
}


}

/// @nodoc
abstract mixin class _$MockRecommendationAnalysisDtoCopyWith<$Res> implements $MockRecommendationAnalysisDtoCopyWith<$Res> {
  factory _$MockRecommendationAnalysisDtoCopyWith(_MockRecommendationAnalysisDto value, $Res Function(_MockRecommendationAnalysisDto) _then) = __$MockRecommendationAnalysisDtoCopyWithImpl;
@override @useResult
$Res call({
 String intent, String summary,@JsonKey(name: 'is_mock') bool isMock
});




}
/// @nodoc
class __$MockRecommendationAnalysisDtoCopyWithImpl<$Res>
    implements _$MockRecommendationAnalysisDtoCopyWith<$Res> {
  __$MockRecommendationAnalysisDtoCopyWithImpl(this._self, this._then);

  final _MockRecommendationAnalysisDto _self;
  final $Res Function(_MockRecommendationAnalysisDto) _then;

/// Create a copy of MockRecommendationAnalysisDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? intent = null,Object? summary = null,Object? isMock = null,}) {
  return _then(_MockRecommendationAnalysisDto(
intent: null == intent ? _self.intent : intent // ignore: cast_nullable_to_non_nullable
as String,summary: null == summary ? _self.summary : summary // ignore: cast_nullable_to_non_nullable
as String,isMock: null == isMock ? _self.isMock : isMock // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc
mixin _$RecommendationScoreComponentsDto {

@JsonKey(name: 'expiration_utilization', fromJson: _asDoubleDefault) double get expirationUtilization;@JsonKey(fromJson: _asDoubleDefault) double get availability;@JsonKey(name: 'preference_fit', fromJson: _asDoubleDefault) double get preferenceFit;@JsonKey(name: 'purchase_minimization', fromJson: _asDoubleDefault) double get purchaseMinimization;
/// Create a copy of RecommendationScoreComponentsDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RecommendationScoreComponentsDtoCopyWith<RecommendationScoreComponentsDto> get copyWith => _$RecommendationScoreComponentsDtoCopyWithImpl<RecommendationScoreComponentsDto>(this as RecommendationScoreComponentsDto, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RecommendationScoreComponentsDto&&(identical(other.expirationUtilization, expirationUtilization) || other.expirationUtilization == expirationUtilization)&&(identical(other.availability, availability) || other.availability == availability)&&(identical(other.preferenceFit, preferenceFit) || other.preferenceFit == preferenceFit)&&(identical(other.purchaseMinimization, purchaseMinimization) || other.purchaseMinimization == purchaseMinimization));
}


@override
int get hashCode => Object.hash(runtimeType,expirationUtilization,availability,preferenceFit,purchaseMinimization);

@override
String toString() {
  return 'RecommendationScoreComponentsDto(expirationUtilization: $expirationUtilization, availability: $availability, preferenceFit: $preferenceFit, purchaseMinimization: $purchaseMinimization)';
}


}

/// @nodoc
abstract mixin class $RecommendationScoreComponentsDtoCopyWith<$Res>  {
  factory $RecommendationScoreComponentsDtoCopyWith(RecommendationScoreComponentsDto value, $Res Function(RecommendationScoreComponentsDto) _then) = _$RecommendationScoreComponentsDtoCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'expiration_utilization', fromJson: _asDoubleDefault) double expirationUtilization,@JsonKey(fromJson: _asDoubleDefault) double availability,@JsonKey(name: 'preference_fit', fromJson: _asDoubleDefault) double preferenceFit,@JsonKey(name: 'purchase_minimization', fromJson: _asDoubleDefault) double purchaseMinimization
});




}
/// @nodoc
class _$RecommendationScoreComponentsDtoCopyWithImpl<$Res>
    implements $RecommendationScoreComponentsDtoCopyWith<$Res> {
  _$RecommendationScoreComponentsDtoCopyWithImpl(this._self, this._then);

  final RecommendationScoreComponentsDto _self;
  final $Res Function(RecommendationScoreComponentsDto) _then;

/// Create a copy of RecommendationScoreComponentsDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? expirationUtilization = null,Object? availability = null,Object? preferenceFit = null,Object? purchaseMinimization = null,}) {
  return _then(_self.copyWith(
expirationUtilization: null == expirationUtilization ? _self.expirationUtilization : expirationUtilization // ignore: cast_nullable_to_non_nullable
as double,availability: null == availability ? _self.availability : availability // ignore: cast_nullable_to_non_nullable
as double,preferenceFit: null == preferenceFit ? _self.preferenceFit : preferenceFit // ignore: cast_nullable_to_non_nullable
as double,purchaseMinimization: null == purchaseMinimization ? _self.purchaseMinimization : purchaseMinimization // ignore: cast_nullable_to_non_nullable
as double,
  ));
}

}


/// Adds pattern-matching-related methods to [RecommendationScoreComponentsDto].
extension RecommendationScoreComponentsDtoPatterns on RecommendationScoreComponentsDto {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _RecommendationScoreComponentsDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _RecommendationScoreComponentsDto() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _RecommendationScoreComponentsDto value)  $default,){
final _that = this;
switch (_that) {
case _RecommendationScoreComponentsDto():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _RecommendationScoreComponentsDto value)?  $default,){
final _that = this;
switch (_that) {
case _RecommendationScoreComponentsDto() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'expiration_utilization', fromJson: _asDoubleDefault)  double expirationUtilization, @JsonKey(fromJson: _asDoubleDefault)  double availability, @JsonKey(name: 'preference_fit', fromJson: _asDoubleDefault)  double preferenceFit, @JsonKey(name: 'purchase_minimization', fromJson: _asDoubleDefault)  double purchaseMinimization)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _RecommendationScoreComponentsDto() when $default != null:
return $default(_that.expirationUtilization,_that.availability,_that.preferenceFit,_that.purchaseMinimization);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'expiration_utilization', fromJson: _asDoubleDefault)  double expirationUtilization, @JsonKey(fromJson: _asDoubleDefault)  double availability, @JsonKey(name: 'preference_fit', fromJson: _asDoubleDefault)  double preferenceFit, @JsonKey(name: 'purchase_minimization', fromJson: _asDoubleDefault)  double purchaseMinimization)  $default,) {final _that = this;
switch (_that) {
case _RecommendationScoreComponentsDto():
return $default(_that.expirationUtilization,_that.availability,_that.preferenceFit,_that.purchaseMinimization);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'expiration_utilization', fromJson: _asDoubleDefault)  double expirationUtilization, @JsonKey(fromJson: _asDoubleDefault)  double availability, @JsonKey(name: 'preference_fit', fromJson: _asDoubleDefault)  double preferenceFit, @JsonKey(name: 'purchase_minimization', fromJson: _asDoubleDefault)  double purchaseMinimization)?  $default,) {final _that = this;
switch (_that) {
case _RecommendationScoreComponentsDto() when $default != null:
return $default(_that.expirationUtilization,_that.availability,_that.preferenceFit,_that.purchaseMinimization);case _:
  return null;

}
}

}

/// @nodoc


class _RecommendationScoreComponentsDto extends RecommendationScoreComponentsDto {
  const _RecommendationScoreComponentsDto({@JsonKey(name: 'expiration_utilization', fromJson: _asDoubleDefault) this.expirationUtilization = 0.0, @JsonKey(fromJson: _asDoubleDefault) this.availability = 0.0, @JsonKey(name: 'preference_fit', fromJson: _asDoubleDefault) this.preferenceFit = 0.0, @JsonKey(name: 'purchase_minimization', fromJson: _asDoubleDefault) this.purchaseMinimization = 0.0}): super._();
  

@override@JsonKey(name: 'expiration_utilization', fromJson: _asDoubleDefault) final  double expirationUtilization;
@override@JsonKey(fromJson: _asDoubleDefault) final  double availability;
@override@JsonKey(name: 'preference_fit', fromJson: _asDoubleDefault) final  double preferenceFit;
@override@JsonKey(name: 'purchase_minimization', fromJson: _asDoubleDefault) final  double purchaseMinimization;

/// Create a copy of RecommendationScoreComponentsDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$RecommendationScoreComponentsDtoCopyWith<_RecommendationScoreComponentsDto> get copyWith => __$RecommendationScoreComponentsDtoCopyWithImpl<_RecommendationScoreComponentsDto>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _RecommendationScoreComponentsDto&&(identical(other.expirationUtilization, expirationUtilization) || other.expirationUtilization == expirationUtilization)&&(identical(other.availability, availability) || other.availability == availability)&&(identical(other.preferenceFit, preferenceFit) || other.preferenceFit == preferenceFit)&&(identical(other.purchaseMinimization, purchaseMinimization) || other.purchaseMinimization == purchaseMinimization));
}


@override
int get hashCode => Object.hash(runtimeType,expirationUtilization,availability,preferenceFit,purchaseMinimization);

@override
String toString() {
  return 'RecommendationScoreComponentsDto(expirationUtilization: $expirationUtilization, availability: $availability, preferenceFit: $preferenceFit, purchaseMinimization: $purchaseMinimization)';
}


}

/// @nodoc
abstract mixin class _$RecommendationScoreComponentsDtoCopyWith<$Res> implements $RecommendationScoreComponentsDtoCopyWith<$Res> {
  factory _$RecommendationScoreComponentsDtoCopyWith(_RecommendationScoreComponentsDto value, $Res Function(_RecommendationScoreComponentsDto) _then) = __$RecommendationScoreComponentsDtoCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'expiration_utilization', fromJson: _asDoubleDefault) double expirationUtilization,@JsonKey(fromJson: _asDoubleDefault) double availability,@JsonKey(name: 'preference_fit', fromJson: _asDoubleDefault) double preferenceFit,@JsonKey(name: 'purchase_minimization', fromJson: _asDoubleDefault) double purchaseMinimization
});




}
/// @nodoc
class __$RecommendationScoreComponentsDtoCopyWithImpl<$Res>
    implements _$RecommendationScoreComponentsDtoCopyWith<$Res> {
  __$RecommendationScoreComponentsDtoCopyWithImpl(this._self, this._then);

  final _RecommendationScoreComponentsDto _self;
  final $Res Function(_RecommendationScoreComponentsDto) _then;

/// Create a copy of RecommendationScoreComponentsDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? expirationUtilization = null,Object? availability = null,Object? preferenceFit = null,Object? purchaseMinimization = null,}) {
  return _then(_RecommendationScoreComponentsDto(
expirationUtilization: null == expirationUtilization ? _self.expirationUtilization : expirationUtilization // ignore: cast_nullable_to_non_nullable
as double,availability: null == availability ? _self.availability : availability // ignore: cast_nullable_to_non_nullable
as double,preferenceFit: null == preferenceFit ? _self.preferenceFit : preferenceFit // ignore: cast_nullable_to_non_nullable
as double,purchaseMinimization: null == purchaseMinimization ? _self.purchaseMinimization : purchaseMinimization // ignore: cast_nullable_to_non_nullable
as double,
  ));
}


}


/// @nodoc
mixin _$RecommendationRankingFeaturesDto {

@JsonKey(name: 'core_coverage', fromJson: _asDoubleDefault) double get coreCoverage;@JsonKey(name: 'core_missing_count', fromJson: _asDoubleDefault) double get coreMissingCount;@JsonKey(name: 'secondary_coverage', fromJson: _asDoubleDefault) double get secondaryCoverage;@JsonKey(name: 'shopping_gap_items', fromJson: _asDoubleDefault) double get shoppingGapItems;@JsonKey(name: 'rescue_weight_g', fromJson: _asDoubleDefault) double get rescueWeightG;@JsonKey(name: 'nutrition_confidence', fromJson: _asDoubleDefault) double get nutritionConfidence;@JsonKey(name: 'kcal_per_serving', fromJson: _asDoubleDefault) double get kcalPerServing;@JsonKey(name: 'protein_per_serving', fromJson: _asDoubleDefault) double get proteinPerServing;@JsonKey(name: 'prep_complexity', fromJson: _asDoubleDefault) double get prepComplexity;
/// Create a copy of RecommendationRankingFeaturesDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RecommendationRankingFeaturesDtoCopyWith<RecommendationRankingFeaturesDto> get copyWith => _$RecommendationRankingFeaturesDtoCopyWithImpl<RecommendationRankingFeaturesDto>(this as RecommendationRankingFeaturesDto, _$identity);

  /// Serializes this RecommendationRankingFeaturesDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RecommendationRankingFeaturesDto&&(identical(other.coreCoverage, coreCoverage) || other.coreCoverage == coreCoverage)&&(identical(other.coreMissingCount, coreMissingCount) || other.coreMissingCount == coreMissingCount)&&(identical(other.secondaryCoverage, secondaryCoverage) || other.secondaryCoverage == secondaryCoverage)&&(identical(other.shoppingGapItems, shoppingGapItems) || other.shoppingGapItems == shoppingGapItems)&&(identical(other.rescueWeightG, rescueWeightG) || other.rescueWeightG == rescueWeightG)&&(identical(other.nutritionConfidence, nutritionConfidence) || other.nutritionConfidence == nutritionConfidence)&&(identical(other.kcalPerServing, kcalPerServing) || other.kcalPerServing == kcalPerServing)&&(identical(other.proteinPerServing, proteinPerServing) || other.proteinPerServing == proteinPerServing)&&(identical(other.prepComplexity, prepComplexity) || other.prepComplexity == prepComplexity));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,coreCoverage,coreMissingCount,secondaryCoverage,shoppingGapItems,rescueWeightG,nutritionConfidence,kcalPerServing,proteinPerServing,prepComplexity);

@override
String toString() {
  return 'RecommendationRankingFeaturesDto(coreCoverage: $coreCoverage, coreMissingCount: $coreMissingCount, secondaryCoverage: $secondaryCoverage, shoppingGapItems: $shoppingGapItems, rescueWeightG: $rescueWeightG, nutritionConfidence: $nutritionConfidence, kcalPerServing: $kcalPerServing, proteinPerServing: $proteinPerServing, prepComplexity: $prepComplexity)';
}


}

/// @nodoc
abstract mixin class $RecommendationRankingFeaturesDtoCopyWith<$Res>  {
  factory $RecommendationRankingFeaturesDtoCopyWith(RecommendationRankingFeaturesDto value, $Res Function(RecommendationRankingFeaturesDto) _then) = _$RecommendationRankingFeaturesDtoCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'core_coverage', fromJson: _asDoubleDefault) double coreCoverage,@JsonKey(name: 'core_missing_count', fromJson: _asDoubleDefault) double coreMissingCount,@JsonKey(name: 'secondary_coverage', fromJson: _asDoubleDefault) double secondaryCoverage,@JsonKey(name: 'shopping_gap_items', fromJson: _asDoubleDefault) double shoppingGapItems,@JsonKey(name: 'rescue_weight_g', fromJson: _asDoubleDefault) double rescueWeightG,@JsonKey(name: 'nutrition_confidence', fromJson: _asDoubleDefault) double nutritionConfidence,@JsonKey(name: 'kcal_per_serving', fromJson: _asDoubleDefault) double kcalPerServing,@JsonKey(name: 'protein_per_serving', fromJson: _asDoubleDefault) double proteinPerServing,@JsonKey(name: 'prep_complexity', fromJson: _asDoubleDefault) double prepComplexity
});




}
/// @nodoc
class _$RecommendationRankingFeaturesDtoCopyWithImpl<$Res>
    implements $RecommendationRankingFeaturesDtoCopyWith<$Res> {
  _$RecommendationRankingFeaturesDtoCopyWithImpl(this._self, this._then);

  final RecommendationRankingFeaturesDto _self;
  final $Res Function(RecommendationRankingFeaturesDto) _then;

/// Create a copy of RecommendationRankingFeaturesDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? coreCoverage = null,Object? coreMissingCount = null,Object? secondaryCoverage = null,Object? shoppingGapItems = null,Object? rescueWeightG = null,Object? nutritionConfidence = null,Object? kcalPerServing = null,Object? proteinPerServing = null,Object? prepComplexity = null,}) {
  return _then(_self.copyWith(
coreCoverage: null == coreCoverage ? _self.coreCoverage : coreCoverage // ignore: cast_nullable_to_non_nullable
as double,coreMissingCount: null == coreMissingCount ? _self.coreMissingCount : coreMissingCount // ignore: cast_nullable_to_non_nullable
as double,secondaryCoverage: null == secondaryCoverage ? _self.secondaryCoverage : secondaryCoverage // ignore: cast_nullable_to_non_nullable
as double,shoppingGapItems: null == shoppingGapItems ? _self.shoppingGapItems : shoppingGapItems // ignore: cast_nullable_to_non_nullable
as double,rescueWeightG: null == rescueWeightG ? _self.rescueWeightG : rescueWeightG // ignore: cast_nullable_to_non_nullable
as double,nutritionConfidence: null == nutritionConfidence ? _self.nutritionConfidence : nutritionConfidence // ignore: cast_nullable_to_non_nullable
as double,kcalPerServing: null == kcalPerServing ? _self.kcalPerServing : kcalPerServing // ignore: cast_nullable_to_non_nullable
as double,proteinPerServing: null == proteinPerServing ? _self.proteinPerServing : proteinPerServing // ignore: cast_nullable_to_non_nullable
as double,prepComplexity: null == prepComplexity ? _self.prepComplexity : prepComplexity // ignore: cast_nullable_to_non_nullable
as double,
  ));
}

}


/// Adds pattern-matching-related methods to [RecommendationRankingFeaturesDto].
extension RecommendationRankingFeaturesDtoPatterns on RecommendationRankingFeaturesDto {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _RecommendationRankingFeaturesDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _RecommendationRankingFeaturesDto() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _RecommendationRankingFeaturesDto value)  $default,){
final _that = this;
switch (_that) {
case _RecommendationRankingFeaturesDto():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _RecommendationRankingFeaturesDto value)?  $default,){
final _that = this;
switch (_that) {
case _RecommendationRankingFeaturesDto() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'core_coverage', fromJson: _asDoubleDefault)  double coreCoverage, @JsonKey(name: 'core_missing_count', fromJson: _asDoubleDefault)  double coreMissingCount, @JsonKey(name: 'secondary_coverage', fromJson: _asDoubleDefault)  double secondaryCoverage, @JsonKey(name: 'shopping_gap_items', fromJson: _asDoubleDefault)  double shoppingGapItems, @JsonKey(name: 'rescue_weight_g', fromJson: _asDoubleDefault)  double rescueWeightG, @JsonKey(name: 'nutrition_confidence', fromJson: _asDoubleDefault)  double nutritionConfidence, @JsonKey(name: 'kcal_per_serving', fromJson: _asDoubleDefault)  double kcalPerServing, @JsonKey(name: 'protein_per_serving', fromJson: _asDoubleDefault)  double proteinPerServing, @JsonKey(name: 'prep_complexity', fromJson: _asDoubleDefault)  double prepComplexity)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _RecommendationRankingFeaturesDto() when $default != null:
return $default(_that.coreCoverage,_that.coreMissingCount,_that.secondaryCoverage,_that.shoppingGapItems,_that.rescueWeightG,_that.nutritionConfidence,_that.kcalPerServing,_that.proteinPerServing,_that.prepComplexity);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'core_coverage', fromJson: _asDoubleDefault)  double coreCoverage, @JsonKey(name: 'core_missing_count', fromJson: _asDoubleDefault)  double coreMissingCount, @JsonKey(name: 'secondary_coverage', fromJson: _asDoubleDefault)  double secondaryCoverage, @JsonKey(name: 'shopping_gap_items', fromJson: _asDoubleDefault)  double shoppingGapItems, @JsonKey(name: 'rescue_weight_g', fromJson: _asDoubleDefault)  double rescueWeightG, @JsonKey(name: 'nutrition_confidence', fromJson: _asDoubleDefault)  double nutritionConfidence, @JsonKey(name: 'kcal_per_serving', fromJson: _asDoubleDefault)  double kcalPerServing, @JsonKey(name: 'protein_per_serving', fromJson: _asDoubleDefault)  double proteinPerServing, @JsonKey(name: 'prep_complexity', fromJson: _asDoubleDefault)  double prepComplexity)  $default,) {final _that = this;
switch (_that) {
case _RecommendationRankingFeaturesDto():
return $default(_that.coreCoverage,_that.coreMissingCount,_that.secondaryCoverage,_that.shoppingGapItems,_that.rescueWeightG,_that.nutritionConfidence,_that.kcalPerServing,_that.proteinPerServing,_that.prepComplexity);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'core_coverage', fromJson: _asDoubleDefault)  double coreCoverage, @JsonKey(name: 'core_missing_count', fromJson: _asDoubleDefault)  double coreMissingCount, @JsonKey(name: 'secondary_coverage', fromJson: _asDoubleDefault)  double secondaryCoverage, @JsonKey(name: 'shopping_gap_items', fromJson: _asDoubleDefault)  double shoppingGapItems, @JsonKey(name: 'rescue_weight_g', fromJson: _asDoubleDefault)  double rescueWeightG, @JsonKey(name: 'nutrition_confidence', fromJson: _asDoubleDefault)  double nutritionConfidence, @JsonKey(name: 'kcal_per_serving', fromJson: _asDoubleDefault)  double kcalPerServing, @JsonKey(name: 'protein_per_serving', fromJson: _asDoubleDefault)  double proteinPerServing, @JsonKey(name: 'prep_complexity', fromJson: _asDoubleDefault)  double prepComplexity)?  $default,) {final _that = this;
switch (_that) {
case _RecommendationRankingFeaturesDto() when $default != null:
return $default(_that.coreCoverage,_that.coreMissingCount,_that.secondaryCoverage,_that.shoppingGapItems,_that.rescueWeightG,_that.nutritionConfidence,_that.kcalPerServing,_that.proteinPerServing,_that.prepComplexity);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _RecommendationRankingFeaturesDto extends RecommendationRankingFeaturesDto {
  const _RecommendationRankingFeaturesDto({@JsonKey(name: 'core_coverage', fromJson: _asDoubleDefault) this.coreCoverage = 0.0, @JsonKey(name: 'core_missing_count', fromJson: _asDoubleDefault) this.coreMissingCount = 0.0, @JsonKey(name: 'secondary_coverage', fromJson: _asDoubleDefault) this.secondaryCoverage = 0.0, @JsonKey(name: 'shopping_gap_items', fromJson: _asDoubleDefault) this.shoppingGapItems = 0.0, @JsonKey(name: 'rescue_weight_g', fromJson: _asDoubleDefault) this.rescueWeightG = 0.0, @JsonKey(name: 'nutrition_confidence', fromJson: _asDoubleDefault) this.nutritionConfidence = 0.0, @JsonKey(name: 'kcal_per_serving', fromJson: _asDoubleDefault) this.kcalPerServing = 0.0, @JsonKey(name: 'protein_per_serving', fromJson: _asDoubleDefault) this.proteinPerServing = 0.0, @JsonKey(name: 'prep_complexity', fromJson: _asDoubleDefault) this.prepComplexity = 0.0}): super._();
  factory _RecommendationRankingFeaturesDto.fromJson(Map<String, dynamic> json) => _$RecommendationRankingFeaturesDtoFromJson(json);

@override@JsonKey(name: 'core_coverage', fromJson: _asDoubleDefault) final  double coreCoverage;
@override@JsonKey(name: 'core_missing_count', fromJson: _asDoubleDefault) final  double coreMissingCount;
@override@JsonKey(name: 'secondary_coverage', fromJson: _asDoubleDefault) final  double secondaryCoverage;
@override@JsonKey(name: 'shopping_gap_items', fromJson: _asDoubleDefault) final  double shoppingGapItems;
@override@JsonKey(name: 'rescue_weight_g', fromJson: _asDoubleDefault) final  double rescueWeightG;
@override@JsonKey(name: 'nutrition_confidence', fromJson: _asDoubleDefault) final  double nutritionConfidence;
@override@JsonKey(name: 'kcal_per_serving', fromJson: _asDoubleDefault) final  double kcalPerServing;
@override@JsonKey(name: 'protein_per_serving', fromJson: _asDoubleDefault) final  double proteinPerServing;
@override@JsonKey(name: 'prep_complexity', fromJson: _asDoubleDefault) final  double prepComplexity;

/// Create a copy of RecommendationRankingFeaturesDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$RecommendationRankingFeaturesDtoCopyWith<_RecommendationRankingFeaturesDto> get copyWith => __$RecommendationRankingFeaturesDtoCopyWithImpl<_RecommendationRankingFeaturesDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$RecommendationRankingFeaturesDtoToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _RecommendationRankingFeaturesDto&&(identical(other.coreCoverage, coreCoverage) || other.coreCoverage == coreCoverage)&&(identical(other.coreMissingCount, coreMissingCount) || other.coreMissingCount == coreMissingCount)&&(identical(other.secondaryCoverage, secondaryCoverage) || other.secondaryCoverage == secondaryCoverage)&&(identical(other.shoppingGapItems, shoppingGapItems) || other.shoppingGapItems == shoppingGapItems)&&(identical(other.rescueWeightG, rescueWeightG) || other.rescueWeightG == rescueWeightG)&&(identical(other.nutritionConfidence, nutritionConfidence) || other.nutritionConfidence == nutritionConfidence)&&(identical(other.kcalPerServing, kcalPerServing) || other.kcalPerServing == kcalPerServing)&&(identical(other.proteinPerServing, proteinPerServing) || other.proteinPerServing == proteinPerServing)&&(identical(other.prepComplexity, prepComplexity) || other.prepComplexity == prepComplexity));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,coreCoverage,coreMissingCount,secondaryCoverage,shoppingGapItems,rescueWeightG,nutritionConfidence,kcalPerServing,proteinPerServing,prepComplexity);

@override
String toString() {
  return 'RecommendationRankingFeaturesDto(coreCoverage: $coreCoverage, coreMissingCount: $coreMissingCount, secondaryCoverage: $secondaryCoverage, shoppingGapItems: $shoppingGapItems, rescueWeightG: $rescueWeightG, nutritionConfidence: $nutritionConfidence, kcalPerServing: $kcalPerServing, proteinPerServing: $proteinPerServing, prepComplexity: $prepComplexity)';
}


}

/// @nodoc
abstract mixin class _$RecommendationRankingFeaturesDtoCopyWith<$Res> implements $RecommendationRankingFeaturesDtoCopyWith<$Res> {
  factory _$RecommendationRankingFeaturesDtoCopyWith(_RecommendationRankingFeaturesDto value, $Res Function(_RecommendationRankingFeaturesDto) _then) = __$RecommendationRankingFeaturesDtoCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'core_coverage', fromJson: _asDoubleDefault) double coreCoverage,@JsonKey(name: 'core_missing_count', fromJson: _asDoubleDefault) double coreMissingCount,@JsonKey(name: 'secondary_coverage', fromJson: _asDoubleDefault) double secondaryCoverage,@JsonKey(name: 'shopping_gap_items', fromJson: _asDoubleDefault) double shoppingGapItems,@JsonKey(name: 'rescue_weight_g', fromJson: _asDoubleDefault) double rescueWeightG,@JsonKey(name: 'nutrition_confidence', fromJson: _asDoubleDefault) double nutritionConfidence,@JsonKey(name: 'kcal_per_serving', fromJson: _asDoubleDefault) double kcalPerServing,@JsonKey(name: 'protein_per_serving', fromJson: _asDoubleDefault) double proteinPerServing,@JsonKey(name: 'prep_complexity', fromJson: _asDoubleDefault) double prepComplexity
});




}
/// @nodoc
class __$RecommendationRankingFeaturesDtoCopyWithImpl<$Res>
    implements _$RecommendationRankingFeaturesDtoCopyWith<$Res> {
  __$RecommendationRankingFeaturesDtoCopyWithImpl(this._self, this._then);

  final _RecommendationRankingFeaturesDto _self;
  final $Res Function(_RecommendationRankingFeaturesDto) _then;

/// Create a copy of RecommendationRankingFeaturesDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? coreCoverage = null,Object? coreMissingCount = null,Object? secondaryCoverage = null,Object? shoppingGapItems = null,Object? rescueWeightG = null,Object? nutritionConfidence = null,Object? kcalPerServing = null,Object? proteinPerServing = null,Object? prepComplexity = null,}) {
  return _then(_RecommendationRankingFeaturesDto(
coreCoverage: null == coreCoverage ? _self.coreCoverage : coreCoverage // ignore: cast_nullable_to_non_nullable
as double,coreMissingCount: null == coreMissingCount ? _self.coreMissingCount : coreMissingCount // ignore: cast_nullable_to_non_nullable
as double,secondaryCoverage: null == secondaryCoverage ? _self.secondaryCoverage : secondaryCoverage // ignore: cast_nullable_to_non_nullable
as double,shoppingGapItems: null == shoppingGapItems ? _self.shoppingGapItems : shoppingGapItems // ignore: cast_nullable_to_non_nullable
as double,rescueWeightG: null == rescueWeightG ? _self.rescueWeightG : rescueWeightG // ignore: cast_nullable_to_non_nullable
as double,nutritionConfidence: null == nutritionConfidence ? _self.nutritionConfidence : nutritionConfidence // ignore: cast_nullable_to_non_nullable
as double,kcalPerServing: null == kcalPerServing ? _self.kcalPerServing : kcalPerServing // ignore: cast_nullable_to_non_nullable
as double,proteinPerServing: null == proteinPerServing ? _self.proteinPerServing : proteinPerServing // ignore: cast_nullable_to_non_nullable
as double,prepComplexity: null == prepComplexity ? _self.prepComplexity : prepComplexity // ignore: cast_nullable_to_non_nullable
as double,
  ));
}


}


/// @nodoc
mixin _$RecommendationTimingsDto {

@JsonKey(name: 'total_ms', fromJson: _asDoubleDefault) double get totalMs;@JsonKey(name: 'candidate_ms', fromJson: _asDoubleDefault) double get candidateMs;@JsonKey(name: 'ranker_ms', fromJson: _asDoubleDefault) double get rankerMs;
/// Create a copy of RecommendationTimingsDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RecommendationTimingsDtoCopyWith<RecommendationTimingsDto> get copyWith => _$RecommendationTimingsDtoCopyWithImpl<RecommendationTimingsDto>(this as RecommendationTimingsDto, _$identity);

  /// Serializes this RecommendationTimingsDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RecommendationTimingsDto&&(identical(other.totalMs, totalMs) || other.totalMs == totalMs)&&(identical(other.candidateMs, candidateMs) || other.candidateMs == candidateMs)&&(identical(other.rankerMs, rankerMs) || other.rankerMs == rankerMs));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,totalMs,candidateMs,rankerMs);

@override
String toString() {
  return 'RecommendationTimingsDto(totalMs: $totalMs, candidateMs: $candidateMs, rankerMs: $rankerMs)';
}


}

/// @nodoc
abstract mixin class $RecommendationTimingsDtoCopyWith<$Res>  {
  factory $RecommendationTimingsDtoCopyWith(RecommendationTimingsDto value, $Res Function(RecommendationTimingsDto) _then) = _$RecommendationTimingsDtoCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'total_ms', fromJson: _asDoubleDefault) double totalMs,@JsonKey(name: 'candidate_ms', fromJson: _asDoubleDefault) double candidateMs,@JsonKey(name: 'ranker_ms', fromJson: _asDoubleDefault) double rankerMs
});




}
/// @nodoc
class _$RecommendationTimingsDtoCopyWithImpl<$Res>
    implements $RecommendationTimingsDtoCopyWith<$Res> {
  _$RecommendationTimingsDtoCopyWithImpl(this._self, this._then);

  final RecommendationTimingsDto _self;
  final $Res Function(RecommendationTimingsDto) _then;

/// Create a copy of RecommendationTimingsDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? totalMs = null,Object? candidateMs = null,Object? rankerMs = null,}) {
  return _then(_self.copyWith(
totalMs: null == totalMs ? _self.totalMs : totalMs // ignore: cast_nullable_to_non_nullable
as double,candidateMs: null == candidateMs ? _self.candidateMs : candidateMs // ignore: cast_nullable_to_non_nullable
as double,rankerMs: null == rankerMs ? _self.rankerMs : rankerMs // ignore: cast_nullable_to_non_nullable
as double,
  ));
}

}


/// Adds pattern-matching-related methods to [RecommendationTimingsDto].
extension RecommendationTimingsDtoPatterns on RecommendationTimingsDto {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _RecommendationTimingsDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _RecommendationTimingsDto() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _RecommendationTimingsDto value)  $default,){
final _that = this;
switch (_that) {
case _RecommendationTimingsDto():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _RecommendationTimingsDto value)?  $default,){
final _that = this;
switch (_that) {
case _RecommendationTimingsDto() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'total_ms', fromJson: _asDoubleDefault)  double totalMs, @JsonKey(name: 'candidate_ms', fromJson: _asDoubleDefault)  double candidateMs, @JsonKey(name: 'ranker_ms', fromJson: _asDoubleDefault)  double rankerMs)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _RecommendationTimingsDto() when $default != null:
return $default(_that.totalMs,_that.candidateMs,_that.rankerMs);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'total_ms', fromJson: _asDoubleDefault)  double totalMs, @JsonKey(name: 'candidate_ms', fromJson: _asDoubleDefault)  double candidateMs, @JsonKey(name: 'ranker_ms', fromJson: _asDoubleDefault)  double rankerMs)  $default,) {final _that = this;
switch (_that) {
case _RecommendationTimingsDto():
return $default(_that.totalMs,_that.candidateMs,_that.rankerMs);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'total_ms', fromJson: _asDoubleDefault)  double totalMs, @JsonKey(name: 'candidate_ms', fromJson: _asDoubleDefault)  double candidateMs, @JsonKey(name: 'ranker_ms', fromJson: _asDoubleDefault)  double rankerMs)?  $default,) {final _that = this;
switch (_that) {
case _RecommendationTimingsDto() when $default != null:
return $default(_that.totalMs,_that.candidateMs,_that.rankerMs);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _RecommendationTimingsDto implements RecommendationTimingsDto {
  const _RecommendationTimingsDto({@JsonKey(name: 'total_ms', fromJson: _asDoubleDefault) this.totalMs = 0.0, @JsonKey(name: 'candidate_ms', fromJson: _asDoubleDefault) this.candidateMs = 0.0, @JsonKey(name: 'ranker_ms', fromJson: _asDoubleDefault) this.rankerMs = 0.0});
  factory _RecommendationTimingsDto.fromJson(Map<String, dynamic> json) => _$RecommendationTimingsDtoFromJson(json);

@override@JsonKey(name: 'total_ms', fromJson: _asDoubleDefault) final  double totalMs;
@override@JsonKey(name: 'candidate_ms', fromJson: _asDoubleDefault) final  double candidateMs;
@override@JsonKey(name: 'ranker_ms', fromJson: _asDoubleDefault) final  double rankerMs;

/// Create a copy of RecommendationTimingsDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$RecommendationTimingsDtoCopyWith<_RecommendationTimingsDto> get copyWith => __$RecommendationTimingsDtoCopyWithImpl<_RecommendationTimingsDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$RecommendationTimingsDtoToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _RecommendationTimingsDto&&(identical(other.totalMs, totalMs) || other.totalMs == totalMs)&&(identical(other.candidateMs, candidateMs) || other.candidateMs == candidateMs)&&(identical(other.rankerMs, rankerMs) || other.rankerMs == rankerMs));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,totalMs,candidateMs,rankerMs);

@override
String toString() {
  return 'RecommendationTimingsDto(totalMs: $totalMs, candidateMs: $candidateMs, rankerMs: $rankerMs)';
}


}

/// @nodoc
abstract mixin class _$RecommendationTimingsDtoCopyWith<$Res> implements $RecommendationTimingsDtoCopyWith<$Res> {
  factory _$RecommendationTimingsDtoCopyWith(_RecommendationTimingsDto value, $Res Function(_RecommendationTimingsDto) _then) = __$RecommendationTimingsDtoCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'total_ms', fromJson: _asDoubleDefault) double totalMs,@JsonKey(name: 'candidate_ms', fromJson: _asDoubleDefault) double candidateMs,@JsonKey(name: 'ranker_ms', fromJson: _asDoubleDefault) double rankerMs
});




}
/// @nodoc
class __$RecommendationTimingsDtoCopyWithImpl<$Res>
    implements _$RecommendationTimingsDtoCopyWith<$Res> {
  __$RecommendationTimingsDtoCopyWithImpl(this._self, this._then);

  final _RecommendationTimingsDto _self;
  final $Res Function(_RecommendationTimingsDto) _then;

/// Create a copy of RecommendationTimingsDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? totalMs = null,Object? candidateMs = null,Object? rankerMs = null,}) {
  return _then(_RecommendationTimingsDto(
totalMs: null == totalMs ? _self.totalMs : totalMs // ignore: cast_nullable_to_non_nullable
as double,candidateMs: null == candidateMs ? _self.candidateMs : candidateMs // ignore: cast_nullable_to_non_nullable
as double,rankerMs: null == rankerMs ? _self.rankerMs : rankerMs // ignore: cast_nullable_to_non_nullable
as double,
  ));
}


}


/// @nodoc
mixin _$RecommendationMissingIngredientDto {

@JsonKey(name: 'master_ingredient_id') String? get masterIngredientId; String get name;@JsonKey(fromJson: _asDoubleDefault) double get quantity; String get unit;
/// Create a copy of RecommendationMissingIngredientDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RecommendationMissingIngredientDtoCopyWith<RecommendationMissingIngredientDto> get copyWith => _$RecommendationMissingIngredientDtoCopyWithImpl<RecommendationMissingIngredientDto>(this as RecommendationMissingIngredientDto, _$identity);

  /// Serializes this RecommendationMissingIngredientDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RecommendationMissingIngredientDto&&(identical(other.masterIngredientId, masterIngredientId) || other.masterIngredientId == masterIngredientId)&&(identical(other.name, name) || other.name == name)&&(identical(other.quantity, quantity) || other.quantity == quantity)&&(identical(other.unit, unit) || other.unit == unit));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,masterIngredientId,name,quantity,unit);

@override
String toString() {
  return 'RecommendationMissingIngredientDto(masterIngredientId: $masterIngredientId, name: $name, quantity: $quantity, unit: $unit)';
}


}

/// @nodoc
abstract mixin class $RecommendationMissingIngredientDtoCopyWith<$Res>  {
  factory $RecommendationMissingIngredientDtoCopyWith(RecommendationMissingIngredientDto value, $Res Function(RecommendationMissingIngredientDto) _then) = _$RecommendationMissingIngredientDtoCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'master_ingredient_id') String? masterIngredientId, String name,@JsonKey(fromJson: _asDoubleDefault) double quantity, String unit
});




}
/// @nodoc
class _$RecommendationMissingIngredientDtoCopyWithImpl<$Res>
    implements $RecommendationMissingIngredientDtoCopyWith<$Res> {
  _$RecommendationMissingIngredientDtoCopyWithImpl(this._self, this._then);

  final RecommendationMissingIngredientDto _self;
  final $Res Function(RecommendationMissingIngredientDto) _then;

/// Create a copy of RecommendationMissingIngredientDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? masterIngredientId = freezed,Object? name = null,Object? quantity = null,Object? unit = null,}) {
  return _then(_self.copyWith(
masterIngredientId: freezed == masterIngredientId ? _self.masterIngredientId : masterIngredientId // ignore: cast_nullable_to_non_nullable
as String?,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,quantity: null == quantity ? _self.quantity : quantity // ignore: cast_nullable_to_non_nullable
as double,unit: null == unit ? _self.unit : unit // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [RecommendationMissingIngredientDto].
extension RecommendationMissingIngredientDtoPatterns on RecommendationMissingIngredientDto {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _RecommendationMissingIngredientDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _RecommendationMissingIngredientDto() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _RecommendationMissingIngredientDto value)  $default,){
final _that = this;
switch (_that) {
case _RecommendationMissingIngredientDto():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _RecommendationMissingIngredientDto value)?  $default,){
final _that = this;
switch (_that) {
case _RecommendationMissingIngredientDto() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'master_ingredient_id')  String? masterIngredientId,  String name, @JsonKey(fromJson: _asDoubleDefault)  double quantity,  String unit)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _RecommendationMissingIngredientDto() when $default != null:
return $default(_that.masterIngredientId,_that.name,_that.quantity,_that.unit);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'master_ingredient_id')  String? masterIngredientId,  String name, @JsonKey(fromJson: _asDoubleDefault)  double quantity,  String unit)  $default,) {final _that = this;
switch (_that) {
case _RecommendationMissingIngredientDto():
return $default(_that.masterIngredientId,_that.name,_that.quantity,_that.unit);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'master_ingredient_id')  String? masterIngredientId,  String name, @JsonKey(fromJson: _asDoubleDefault)  double quantity,  String unit)?  $default,) {final _that = this;
switch (_that) {
case _RecommendationMissingIngredientDto() when $default != null:
return $default(_that.masterIngredientId,_that.name,_that.quantity,_that.unit);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _RecommendationMissingIngredientDto extends RecommendationMissingIngredientDto {
  const _RecommendationMissingIngredientDto({@JsonKey(name: 'master_ingredient_id') this.masterIngredientId, required this.name, @JsonKey(fromJson: _asDoubleDefault) this.quantity = 0.0, this.unit = ''}): super._();
  factory _RecommendationMissingIngredientDto.fromJson(Map<String, dynamic> json) => _$RecommendationMissingIngredientDtoFromJson(json);

@override@JsonKey(name: 'master_ingredient_id') final  String? masterIngredientId;
@override final  String name;
@override@JsonKey(fromJson: _asDoubleDefault) final  double quantity;
@override@JsonKey() final  String unit;

/// Create a copy of RecommendationMissingIngredientDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$RecommendationMissingIngredientDtoCopyWith<_RecommendationMissingIngredientDto> get copyWith => __$RecommendationMissingIngredientDtoCopyWithImpl<_RecommendationMissingIngredientDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$RecommendationMissingIngredientDtoToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _RecommendationMissingIngredientDto&&(identical(other.masterIngredientId, masterIngredientId) || other.masterIngredientId == masterIngredientId)&&(identical(other.name, name) || other.name == name)&&(identical(other.quantity, quantity) || other.quantity == quantity)&&(identical(other.unit, unit) || other.unit == unit));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,masterIngredientId,name,quantity,unit);

@override
String toString() {
  return 'RecommendationMissingIngredientDto(masterIngredientId: $masterIngredientId, name: $name, quantity: $quantity, unit: $unit)';
}


}

/// @nodoc
abstract mixin class _$RecommendationMissingIngredientDtoCopyWith<$Res> implements $RecommendationMissingIngredientDtoCopyWith<$Res> {
  factory _$RecommendationMissingIngredientDtoCopyWith(_RecommendationMissingIngredientDto value, $Res Function(_RecommendationMissingIngredientDto) _then) = __$RecommendationMissingIngredientDtoCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'master_ingredient_id') String? masterIngredientId, String name,@JsonKey(fromJson: _asDoubleDefault) double quantity, String unit
});




}
/// @nodoc
class __$RecommendationMissingIngredientDtoCopyWithImpl<$Res>
    implements _$RecommendationMissingIngredientDtoCopyWith<$Res> {
  __$RecommendationMissingIngredientDtoCopyWithImpl(this._self, this._then);

  final _RecommendationMissingIngredientDto _self;
  final $Res Function(_RecommendationMissingIngredientDto) _then;

/// Create a copy of RecommendationMissingIngredientDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? masterIngredientId = freezed,Object? name = null,Object? quantity = null,Object? unit = null,}) {
  return _then(_RecommendationMissingIngredientDto(
masterIngredientId: freezed == masterIngredientId ? _self.masterIngredientId : masterIngredientId // ignore: cast_nullable_to_non_nullable
as String?,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,quantity: null == quantity ? _self.quantity : quantity // ignore: cast_nullable_to_non_nullable
as double,unit: null == unit ? _self.unit : unit // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$RecommendationItemDto {

@JsonKey(name: 'recipe_id') String get recipeId;@JsonKey(name: 'recipe_name') String get recipeName; int get rank;@JsonKey(fromJson: _asDoubleDefault) double get score;@JsonKey(name: 'rank_score', fromJson: _asDoubleDefault) double get rankScore;@JsonKey(name: 'ranking_features') RecommendationRankingFeaturesDto get rankingFeatures;@JsonKey(name: 'score_components') RecommendationScoreComponentsDto get scoreComponents;@JsonKey(name: 'missing_ingredients') List<RecommendationMissingIngredientDto> get missingIngredients;@JsonKey(name: 'matched_ingredients') List<RecommendationMissingIngredientDto> get matchedIngredients;@JsonKey(name: 'optional_ingredients') List<RecommendationMissingIngredientDto> get optionalIngredients;@JsonKey(name: 'near_expiry_ingredients') List<String> get nearExpiryIngredients;@JsonKey(name: 'rescued_details') List<RecommendationRescuedItemDto> get rescuedDetails;@JsonKey(name: 'fit_reasons') List<String> get fitReasons;@JsonKey(name: 'personalization_tier') String get personalizationTier; List<CulinaryAdaptationDto> get adaptations; String get explanation; String get provider;@JsonKey(name: 'status_badge') String get statusBadge;@JsonKey(name: 'model_version') String get modelVersion;// Optional embedded dish for backward compatibility with legacy fixtures/mocks
 DishDto? get dish;
/// Create a copy of RecommendationItemDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RecommendationItemDtoCopyWith<RecommendationItemDto> get copyWith => _$RecommendationItemDtoCopyWithImpl<RecommendationItemDto>(this as RecommendationItemDto, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RecommendationItemDto&&(identical(other.recipeId, recipeId) || other.recipeId == recipeId)&&(identical(other.recipeName, recipeName) || other.recipeName == recipeName)&&(identical(other.rank, rank) || other.rank == rank)&&(identical(other.score, score) || other.score == score)&&(identical(other.rankScore, rankScore) || other.rankScore == rankScore)&&(identical(other.rankingFeatures, rankingFeatures) || other.rankingFeatures == rankingFeatures)&&(identical(other.scoreComponents, scoreComponents) || other.scoreComponents == scoreComponents)&&const DeepCollectionEquality().equals(other.missingIngredients, missingIngredients)&&const DeepCollectionEquality().equals(other.matchedIngredients, matchedIngredients)&&const DeepCollectionEquality().equals(other.optionalIngredients, optionalIngredients)&&const DeepCollectionEquality().equals(other.nearExpiryIngredients, nearExpiryIngredients)&&const DeepCollectionEquality().equals(other.rescuedDetails, rescuedDetails)&&const DeepCollectionEquality().equals(other.fitReasons, fitReasons)&&(identical(other.personalizationTier, personalizationTier) || other.personalizationTier == personalizationTier)&&const DeepCollectionEquality().equals(other.adaptations, adaptations)&&(identical(other.explanation, explanation) || other.explanation == explanation)&&(identical(other.provider, provider) || other.provider == provider)&&(identical(other.statusBadge, statusBadge) || other.statusBadge == statusBadge)&&(identical(other.modelVersion, modelVersion) || other.modelVersion == modelVersion)&&(identical(other.dish, dish) || other.dish == dish));
}


@override
int get hashCode => Object.hashAll([runtimeType,recipeId,recipeName,rank,score,rankScore,rankingFeatures,scoreComponents,const DeepCollectionEquality().hash(missingIngredients),const DeepCollectionEquality().hash(matchedIngredients),const DeepCollectionEquality().hash(optionalIngredients),const DeepCollectionEquality().hash(nearExpiryIngredients),const DeepCollectionEquality().hash(rescuedDetails),const DeepCollectionEquality().hash(fitReasons),personalizationTier,const DeepCollectionEquality().hash(adaptations),explanation,provider,statusBadge,modelVersion,dish]);

@override
String toString() {
  return 'RecommendationItemDto(recipeId: $recipeId, recipeName: $recipeName, rank: $rank, score: $score, rankScore: $rankScore, rankingFeatures: $rankingFeatures, scoreComponents: $scoreComponents, missingIngredients: $missingIngredients, matchedIngredients: $matchedIngredients, optionalIngredients: $optionalIngredients, nearExpiryIngredients: $nearExpiryIngredients, rescuedDetails: $rescuedDetails, fitReasons: $fitReasons, personalizationTier: $personalizationTier, adaptations: $adaptations, explanation: $explanation, provider: $provider, statusBadge: $statusBadge, modelVersion: $modelVersion, dish: $dish)';
}


}

/// @nodoc
abstract mixin class $RecommendationItemDtoCopyWith<$Res>  {
  factory $RecommendationItemDtoCopyWith(RecommendationItemDto value, $Res Function(RecommendationItemDto) _then) = _$RecommendationItemDtoCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'recipe_id') String recipeId,@JsonKey(name: 'recipe_name') String recipeName, int rank,@JsonKey(fromJson: _asDoubleDefault) double score,@JsonKey(name: 'rank_score', fromJson: _asDoubleDefault) double rankScore,@JsonKey(name: 'ranking_features') RecommendationRankingFeaturesDto rankingFeatures,@JsonKey(name: 'score_components') RecommendationScoreComponentsDto scoreComponents,@JsonKey(name: 'missing_ingredients') List<RecommendationMissingIngredientDto> missingIngredients,@JsonKey(name: 'matched_ingredients') List<RecommendationMissingIngredientDto> matchedIngredients,@JsonKey(name: 'optional_ingredients') List<RecommendationMissingIngredientDto> optionalIngredients,@JsonKey(name: 'near_expiry_ingredients') List<String> nearExpiryIngredients,@JsonKey(name: 'rescued_details') List<RecommendationRescuedItemDto> rescuedDetails,@JsonKey(name: 'fit_reasons') List<String> fitReasons,@JsonKey(name: 'personalization_tier') String personalizationTier, List<CulinaryAdaptationDto> adaptations, String explanation, String provider,@JsonKey(name: 'status_badge') String statusBadge,@JsonKey(name: 'model_version') String modelVersion, DishDto? dish
});


$RecommendationRankingFeaturesDtoCopyWith<$Res> get rankingFeatures;$RecommendationScoreComponentsDtoCopyWith<$Res> get scoreComponents;$DishDtoCopyWith<$Res>? get dish;

}
/// @nodoc
class _$RecommendationItemDtoCopyWithImpl<$Res>
    implements $RecommendationItemDtoCopyWith<$Res> {
  _$RecommendationItemDtoCopyWithImpl(this._self, this._then);

  final RecommendationItemDto _self;
  final $Res Function(RecommendationItemDto) _then;

/// Create a copy of RecommendationItemDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? recipeId = null,Object? recipeName = null,Object? rank = null,Object? score = null,Object? rankScore = null,Object? rankingFeatures = null,Object? scoreComponents = null,Object? missingIngredients = null,Object? matchedIngredients = null,Object? optionalIngredients = null,Object? nearExpiryIngredients = null,Object? rescuedDetails = null,Object? fitReasons = null,Object? personalizationTier = null,Object? adaptations = null,Object? explanation = null,Object? provider = null,Object? statusBadge = null,Object? modelVersion = null,Object? dish = freezed,}) {
  return _then(_self.copyWith(
recipeId: null == recipeId ? _self.recipeId : recipeId // ignore: cast_nullable_to_non_nullable
as String,recipeName: null == recipeName ? _self.recipeName : recipeName // ignore: cast_nullable_to_non_nullable
as String,rank: null == rank ? _self.rank : rank // ignore: cast_nullable_to_non_nullable
as int,score: null == score ? _self.score : score // ignore: cast_nullable_to_non_nullable
as double,rankScore: null == rankScore ? _self.rankScore : rankScore // ignore: cast_nullable_to_non_nullable
as double,rankingFeatures: null == rankingFeatures ? _self.rankingFeatures : rankingFeatures // ignore: cast_nullable_to_non_nullable
as RecommendationRankingFeaturesDto,scoreComponents: null == scoreComponents ? _self.scoreComponents : scoreComponents // ignore: cast_nullable_to_non_nullable
as RecommendationScoreComponentsDto,missingIngredients: null == missingIngredients ? _self.missingIngredients : missingIngredients // ignore: cast_nullable_to_non_nullable
as List<RecommendationMissingIngredientDto>,matchedIngredients: null == matchedIngredients ? _self.matchedIngredients : matchedIngredients // ignore: cast_nullable_to_non_nullable
as List<RecommendationMissingIngredientDto>,optionalIngredients: null == optionalIngredients ? _self.optionalIngredients : optionalIngredients // ignore: cast_nullable_to_non_nullable
as List<RecommendationMissingIngredientDto>,nearExpiryIngredients: null == nearExpiryIngredients ? _self.nearExpiryIngredients : nearExpiryIngredients // ignore: cast_nullable_to_non_nullable
as List<String>,rescuedDetails: null == rescuedDetails ? _self.rescuedDetails : rescuedDetails // ignore: cast_nullable_to_non_nullable
as List<RecommendationRescuedItemDto>,fitReasons: null == fitReasons ? _self.fitReasons : fitReasons // ignore: cast_nullable_to_non_nullable
as List<String>,personalizationTier: null == personalizationTier ? _self.personalizationTier : personalizationTier // ignore: cast_nullable_to_non_nullable
as String,adaptations: null == adaptations ? _self.adaptations : adaptations // ignore: cast_nullable_to_non_nullable
as List<CulinaryAdaptationDto>,explanation: null == explanation ? _self.explanation : explanation // ignore: cast_nullable_to_non_nullable
as String,provider: null == provider ? _self.provider : provider // ignore: cast_nullable_to_non_nullable
as String,statusBadge: null == statusBadge ? _self.statusBadge : statusBadge // ignore: cast_nullable_to_non_nullable
as String,modelVersion: null == modelVersion ? _self.modelVersion : modelVersion // ignore: cast_nullable_to_non_nullable
as String,dish: freezed == dish ? _self.dish : dish // ignore: cast_nullable_to_non_nullable
as DishDto?,
  ));
}
/// Create a copy of RecommendationItemDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$RecommendationRankingFeaturesDtoCopyWith<$Res> get rankingFeatures {
  
  return $RecommendationRankingFeaturesDtoCopyWith<$Res>(_self.rankingFeatures, (value) {
    return _then(_self.copyWith(rankingFeatures: value));
  });
}/// Create a copy of RecommendationItemDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$RecommendationScoreComponentsDtoCopyWith<$Res> get scoreComponents {
  
  return $RecommendationScoreComponentsDtoCopyWith<$Res>(_self.scoreComponents, (value) {
    return _then(_self.copyWith(scoreComponents: value));
  });
}/// Create a copy of RecommendationItemDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DishDtoCopyWith<$Res>? get dish {
    if (_self.dish == null) {
    return null;
  }

  return $DishDtoCopyWith<$Res>(_self.dish!, (value) {
    return _then(_self.copyWith(dish: value));
  });
}
}


/// Adds pattern-matching-related methods to [RecommendationItemDto].
extension RecommendationItemDtoPatterns on RecommendationItemDto {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _RecommendationItemDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _RecommendationItemDto() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _RecommendationItemDto value)  $default,){
final _that = this;
switch (_that) {
case _RecommendationItemDto():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _RecommendationItemDto value)?  $default,){
final _that = this;
switch (_that) {
case _RecommendationItemDto() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'recipe_id')  String recipeId, @JsonKey(name: 'recipe_name')  String recipeName,  int rank, @JsonKey(fromJson: _asDoubleDefault)  double score, @JsonKey(name: 'rank_score', fromJson: _asDoubleDefault)  double rankScore, @JsonKey(name: 'ranking_features')  RecommendationRankingFeaturesDto rankingFeatures, @JsonKey(name: 'score_components')  RecommendationScoreComponentsDto scoreComponents, @JsonKey(name: 'missing_ingredients')  List<RecommendationMissingIngredientDto> missingIngredients, @JsonKey(name: 'matched_ingredients')  List<RecommendationMissingIngredientDto> matchedIngredients, @JsonKey(name: 'optional_ingredients')  List<RecommendationMissingIngredientDto> optionalIngredients, @JsonKey(name: 'near_expiry_ingredients')  List<String> nearExpiryIngredients, @JsonKey(name: 'rescued_details')  List<RecommendationRescuedItemDto> rescuedDetails, @JsonKey(name: 'fit_reasons')  List<String> fitReasons, @JsonKey(name: 'personalization_tier')  String personalizationTier,  List<CulinaryAdaptationDto> adaptations,  String explanation,  String provider, @JsonKey(name: 'status_badge')  String statusBadge, @JsonKey(name: 'model_version')  String modelVersion,  DishDto? dish)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _RecommendationItemDto() when $default != null:
return $default(_that.recipeId,_that.recipeName,_that.rank,_that.score,_that.rankScore,_that.rankingFeatures,_that.scoreComponents,_that.missingIngredients,_that.matchedIngredients,_that.optionalIngredients,_that.nearExpiryIngredients,_that.rescuedDetails,_that.fitReasons,_that.personalizationTier,_that.adaptations,_that.explanation,_that.provider,_that.statusBadge,_that.modelVersion,_that.dish);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'recipe_id')  String recipeId, @JsonKey(name: 'recipe_name')  String recipeName,  int rank, @JsonKey(fromJson: _asDoubleDefault)  double score, @JsonKey(name: 'rank_score', fromJson: _asDoubleDefault)  double rankScore, @JsonKey(name: 'ranking_features')  RecommendationRankingFeaturesDto rankingFeatures, @JsonKey(name: 'score_components')  RecommendationScoreComponentsDto scoreComponents, @JsonKey(name: 'missing_ingredients')  List<RecommendationMissingIngredientDto> missingIngredients, @JsonKey(name: 'matched_ingredients')  List<RecommendationMissingIngredientDto> matchedIngredients, @JsonKey(name: 'optional_ingredients')  List<RecommendationMissingIngredientDto> optionalIngredients, @JsonKey(name: 'near_expiry_ingredients')  List<String> nearExpiryIngredients, @JsonKey(name: 'rescued_details')  List<RecommendationRescuedItemDto> rescuedDetails, @JsonKey(name: 'fit_reasons')  List<String> fitReasons, @JsonKey(name: 'personalization_tier')  String personalizationTier,  List<CulinaryAdaptationDto> adaptations,  String explanation,  String provider, @JsonKey(name: 'status_badge')  String statusBadge, @JsonKey(name: 'model_version')  String modelVersion,  DishDto? dish)  $default,) {final _that = this;
switch (_that) {
case _RecommendationItemDto():
return $default(_that.recipeId,_that.recipeName,_that.rank,_that.score,_that.rankScore,_that.rankingFeatures,_that.scoreComponents,_that.missingIngredients,_that.matchedIngredients,_that.optionalIngredients,_that.nearExpiryIngredients,_that.rescuedDetails,_that.fitReasons,_that.personalizationTier,_that.adaptations,_that.explanation,_that.provider,_that.statusBadge,_that.modelVersion,_that.dish);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'recipe_id')  String recipeId, @JsonKey(name: 'recipe_name')  String recipeName,  int rank, @JsonKey(fromJson: _asDoubleDefault)  double score, @JsonKey(name: 'rank_score', fromJson: _asDoubleDefault)  double rankScore, @JsonKey(name: 'ranking_features')  RecommendationRankingFeaturesDto rankingFeatures, @JsonKey(name: 'score_components')  RecommendationScoreComponentsDto scoreComponents, @JsonKey(name: 'missing_ingredients')  List<RecommendationMissingIngredientDto> missingIngredients, @JsonKey(name: 'matched_ingredients')  List<RecommendationMissingIngredientDto> matchedIngredients, @JsonKey(name: 'optional_ingredients')  List<RecommendationMissingIngredientDto> optionalIngredients, @JsonKey(name: 'near_expiry_ingredients')  List<String> nearExpiryIngredients, @JsonKey(name: 'rescued_details')  List<RecommendationRescuedItemDto> rescuedDetails, @JsonKey(name: 'fit_reasons')  List<String> fitReasons, @JsonKey(name: 'personalization_tier')  String personalizationTier,  List<CulinaryAdaptationDto> adaptations,  String explanation,  String provider, @JsonKey(name: 'status_badge')  String statusBadge, @JsonKey(name: 'model_version')  String modelVersion,  DishDto? dish)?  $default,) {final _that = this;
switch (_that) {
case _RecommendationItemDto() when $default != null:
return $default(_that.recipeId,_that.recipeName,_that.rank,_that.score,_that.rankScore,_that.rankingFeatures,_that.scoreComponents,_that.missingIngredients,_that.matchedIngredients,_that.optionalIngredients,_that.nearExpiryIngredients,_that.rescuedDetails,_that.fitReasons,_that.personalizationTier,_that.adaptations,_that.explanation,_that.provider,_that.statusBadge,_that.modelVersion,_that.dish);case _:
  return null;

}
}

}

/// @nodoc


class _RecommendationItemDto extends RecommendationItemDto {
  const _RecommendationItemDto({@JsonKey(name: 'recipe_id') required this.recipeId, @JsonKey(name: 'recipe_name') required this.recipeName, this.rank = 1, @JsonKey(fromJson: _asDoubleDefault) this.score = 0.0, @JsonKey(name: 'rank_score', fromJson: _asDoubleDefault) this.rankScore = 0.0, @JsonKey(name: 'ranking_features') this.rankingFeatures = const RecommendationRankingFeaturesDto(), @JsonKey(name: 'score_components') this.scoreComponents = const RecommendationScoreComponentsDto(), @JsonKey(name: 'missing_ingredients') final  List<RecommendationMissingIngredientDto> missingIngredients = const <RecommendationMissingIngredientDto>[], @JsonKey(name: 'matched_ingredients') final  List<RecommendationMissingIngredientDto> matchedIngredients = const <RecommendationMissingIngredientDto>[], @JsonKey(name: 'optional_ingredients') final  List<RecommendationMissingIngredientDto> optionalIngredients = const <RecommendationMissingIngredientDto>[], @JsonKey(name: 'near_expiry_ingredients') final  List<String> nearExpiryIngredients = const <String>[], @JsonKey(name: 'rescued_details') final  List<RecommendationRescuedItemDto> rescuedDetails = const <RecommendationRescuedItemDto>[], @JsonKey(name: 'fit_reasons') final  List<String> fitReasons = const <String>[], @JsonKey(name: 'personalization_tier') this.personalizationTier = 'FIT', final  List<CulinaryAdaptationDto> adaptations = const <CulinaryAdaptationDto>[], this.explanation = '', this.provider = '', @JsonKey(name: 'status_badge') this.statusBadge = '', @JsonKey(name: 'model_version') this.modelVersion = '', this.dish}): _missingIngredients = missingIngredients,_matchedIngredients = matchedIngredients,_optionalIngredients = optionalIngredients,_nearExpiryIngredients = nearExpiryIngredients,_rescuedDetails = rescuedDetails,_fitReasons = fitReasons,_adaptations = adaptations,super._();
  

@override@JsonKey(name: 'recipe_id') final  String recipeId;
@override@JsonKey(name: 'recipe_name') final  String recipeName;
@override@JsonKey() final  int rank;
@override@JsonKey(fromJson: _asDoubleDefault) final  double score;
@override@JsonKey(name: 'rank_score', fromJson: _asDoubleDefault) final  double rankScore;
@override@JsonKey(name: 'ranking_features') final  RecommendationRankingFeaturesDto rankingFeatures;
@override@JsonKey(name: 'score_components') final  RecommendationScoreComponentsDto scoreComponents;
 final  List<RecommendationMissingIngredientDto> _missingIngredients;
@override@JsonKey(name: 'missing_ingredients') List<RecommendationMissingIngredientDto> get missingIngredients {
  if (_missingIngredients is EqualUnmodifiableListView) return _missingIngredients;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_missingIngredients);
}

 final  List<RecommendationMissingIngredientDto> _matchedIngredients;
@override@JsonKey(name: 'matched_ingredients') List<RecommendationMissingIngredientDto> get matchedIngredients {
  if (_matchedIngredients is EqualUnmodifiableListView) return _matchedIngredients;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_matchedIngredients);
}

 final  List<RecommendationMissingIngredientDto> _optionalIngredients;
@override@JsonKey(name: 'optional_ingredients') List<RecommendationMissingIngredientDto> get optionalIngredients {
  if (_optionalIngredients is EqualUnmodifiableListView) return _optionalIngredients;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_optionalIngredients);
}

 final  List<String> _nearExpiryIngredients;
@override@JsonKey(name: 'near_expiry_ingredients') List<String> get nearExpiryIngredients {
  if (_nearExpiryIngredients is EqualUnmodifiableListView) return _nearExpiryIngredients;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_nearExpiryIngredients);
}

 final  List<RecommendationRescuedItemDto> _rescuedDetails;
@override@JsonKey(name: 'rescued_details') List<RecommendationRescuedItemDto> get rescuedDetails {
  if (_rescuedDetails is EqualUnmodifiableListView) return _rescuedDetails;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_rescuedDetails);
}

 final  List<String> _fitReasons;
@override@JsonKey(name: 'fit_reasons') List<String> get fitReasons {
  if (_fitReasons is EqualUnmodifiableListView) return _fitReasons;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_fitReasons);
}

@override@JsonKey(name: 'personalization_tier') final  String personalizationTier;
 final  List<CulinaryAdaptationDto> _adaptations;
@override@JsonKey() List<CulinaryAdaptationDto> get adaptations {
  if (_adaptations is EqualUnmodifiableListView) return _adaptations;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_adaptations);
}

@override@JsonKey() final  String explanation;
@override@JsonKey() final  String provider;
@override@JsonKey(name: 'status_badge') final  String statusBadge;
@override@JsonKey(name: 'model_version') final  String modelVersion;
// Optional embedded dish for backward compatibility with legacy fixtures/mocks
@override final  DishDto? dish;

/// Create a copy of RecommendationItemDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$RecommendationItemDtoCopyWith<_RecommendationItemDto> get copyWith => __$RecommendationItemDtoCopyWithImpl<_RecommendationItemDto>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _RecommendationItemDto&&(identical(other.recipeId, recipeId) || other.recipeId == recipeId)&&(identical(other.recipeName, recipeName) || other.recipeName == recipeName)&&(identical(other.rank, rank) || other.rank == rank)&&(identical(other.score, score) || other.score == score)&&(identical(other.rankScore, rankScore) || other.rankScore == rankScore)&&(identical(other.rankingFeatures, rankingFeatures) || other.rankingFeatures == rankingFeatures)&&(identical(other.scoreComponents, scoreComponents) || other.scoreComponents == scoreComponents)&&const DeepCollectionEquality().equals(other._missingIngredients, _missingIngredients)&&const DeepCollectionEquality().equals(other._matchedIngredients, _matchedIngredients)&&const DeepCollectionEquality().equals(other._optionalIngredients, _optionalIngredients)&&const DeepCollectionEquality().equals(other._nearExpiryIngredients, _nearExpiryIngredients)&&const DeepCollectionEquality().equals(other._rescuedDetails, _rescuedDetails)&&const DeepCollectionEquality().equals(other._fitReasons, _fitReasons)&&(identical(other.personalizationTier, personalizationTier) || other.personalizationTier == personalizationTier)&&const DeepCollectionEquality().equals(other._adaptations, _adaptations)&&(identical(other.explanation, explanation) || other.explanation == explanation)&&(identical(other.provider, provider) || other.provider == provider)&&(identical(other.statusBadge, statusBadge) || other.statusBadge == statusBadge)&&(identical(other.modelVersion, modelVersion) || other.modelVersion == modelVersion)&&(identical(other.dish, dish) || other.dish == dish));
}


@override
int get hashCode => Object.hashAll([runtimeType,recipeId,recipeName,rank,score,rankScore,rankingFeatures,scoreComponents,const DeepCollectionEquality().hash(_missingIngredients),const DeepCollectionEquality().hash(_matchedIngredients),const DeepCollectionEquality().hash(_optionalIngredients),const DeepCollectionEquality().hash(_nearExpiryIngredients),const DeepCollectionEquality().hash(_rescuedDetails),const DeepCollectionEquality().hash(_fitReasons),personalizationTier,const DeepCollectionEquality().hash(_adaptations),explanation,provider,statusBadge,modelVersion,dish]);

@override
String toString() {
  return 'RecommendationItemDto(recipeId: $recipeId, recipeName: $recipeName, rank: $rank, score: $score, rankScore: $rankScore, rankingFeatures: $rankingFeatures, scoreComponents: $scoreComponents, missingIngredients: $missingIngredients, matchedIngredients: $matchedIngredients, optionalIngredients: $optionalIngredients, nearExpiryIngredients: $nearExpiryIngredients, rescuedDetails: $rescuedDetails, fitReasons: $fitReasons, personalizationTier: $personalizationTier, adaptations: $adaptations, explanation: $explanation, provider: $provider, statusBadge: $statusBadge, modelVersion: $modelVersion, dish: $dish)';
}


}

/// @nodoc
abstract mixin class _$RecommendationItemDtoCopyWith<$Res> implements $RecommendationItemDtoCopyWith<$Res> {
  factory _$RecommendationItemDtoCopyWith(_RecommendationItemDto value, $Res Function(_RecommendationItemDto) _then) = __$RecommendationItemDtoCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'recipe_id') String recipeId,@JsonKey(name: 'recipe_name') String recipeName, int rank,@JsonKey(fromJson: _asDoubleDefault) double score,@JsonKey(name: 'rank_score', fromJson: _asDoubleDefault) double rankScore,@JsonKey(name: 'ranking_features') RecommendationRankingFeaturesDto rankingFeatures,@JsonKey(name: 'score_components') RecommendationScoreComponentsDto scoreComponents,@JsonKey(name: 'missing_ingredients') List<RecommendationMissingIngredientDto> missingIngredients,@JsonKey(name: 'matched_ingredients') List<RecommendationMissingIngredientDto> matchedIngredients,@JsonKey(name: 'optional_ingredients') List<RecommendationMissingIngredientDto> optionalIngredients,@JsonKey(name: 'near_expiry_ingredients') List<String> nearExpiryIngredients,@JsonKey(name: 'rescued_details') List<RecommendationRescuedItemDto> rescuedDetails,@JsonKey(name: 'fit_reasons') List<String> fitReasons,@JsonKey(name: 'personalization_tier') String personalizationTier, List<CulinaryAdaptationDto> adaptations, String explanation, String provider,@JsonKey(name: 'status_badge') String statusBadge,@JsonKey(name: 'model_version') String modelVersion, DishDto? dish
});


@override $RecommendationRankingFeaturesDtoCopyWith<$Res> get rankingFeatures;@override $RecommendationScoreComponentsDtoCopyWith<$Res> get scoreComponents;@override $DishDtoCopyWith<$Res>? get dish;

}
/// @nodoc
class __$RecommendationItemDtoCopyWithImpl<$Res>
    implements _$RecommendationItemDtoCopyWith<$Res> {
  __$RecommendationItemDtoCopyWithImpl(this._self, this._then);

  final _RecommendationItemDto _self;
  final $Res Function(_RecommendationItemDto) _then;

/// Create a copy of RecommendationItemDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? recipeId = null,Object? recipeName = null,Object? rank = null,Object? score = null,Object? rankScore = null,Object? rankingFeatures = null,Object? scoreComponents = null,Object? missingIngredients = null,Object? matchedIngredients = null,Object? optionalIngredients = null,Object? nearExpiryIngredients = null,Object? rescuedDetails = null,Object? fitReasons = null,Object? personalizationTier = null,Object? adaptations = null,Object? explanation = null,Object? provider = null,Object? statusBadge = null,Object? modelVersion = null,Object? dish = freezed,}) {
  return _then(_RecommendationItemDto(
recipeId: null == recipeId ? _self.recipeId : recipeId // ignore: cast_nullable_to_non_nullable
as String,recipeName: null == recipeName ? _self.recipeName : recipeName // ignore: cast_nullable_to_non_nullable
as String,rank: null == rank ? _self.rank : rank // ignore: cast_nullable_to_non_nullable
as int,score: null == score ? _self.score : score // ignore: cast_nullable_to_non_nullable
as double,rankScore: null == rankScore ? _self.rankScore : rankScore // ignore: cast_nullable_to_non_nullable
as double,rankingFeatures: null == rankingFeatures ? _self.rankingFeatures : rankingFeatures // ignore: cast_nullable_to_non_nullable
as RecommendationRankingFeaturesDto,scoreComponents: null == scoreComponents ? _self.scoreComponents : scoreComponents // ignore: cast_nullable_to_non_nullable
as RecommendationScoreComponentsDto,missingIngredients: null == missingIngredients ? _self._missingIngredients : missingIngredients // ignore: cast_nullable_to_non_nullable
as List<RecommendationMissingIngredientDto>,matchedIngredients: null == matchedIngredients ? _self._matchedIngredients : matchedIngredients // ignore: cast_nullable_to_non_nullable
as List<RecommendationMissingIngredientDto>,optionalIngredients: null == optionalIngredients ? _self._optionalIngredients : optionalIngredients // ignore: cast_nullable_to_non_nullable
as List<RecommendationMissingIngredientDto>,nearExpiryIngredients: null == nearExpiryIngredients ? _self._nearExpiryIngredients : nearExpiryIngredients // ignore: cast_nullable_to_non_nullable
as List<String>,rescuedDetails: null == rescuedDetails ? _self._rescuedDetails : rescuedDetails // ignore: cast_nullable_to_non_nullable
as List<RecommendationRescuedItemDto>,fitReasons: null == fitReasons ? _self._fitReasons : fitReasons // ignore: cast_nullable_to_non_nullable
as List<String>,personalizationTier: null == personalizationTier ? _self.personalizationTier : personalizationTier // ignore: cast_nullable_to_non_nullable
as String,adaptations: null == adaptations ? _self._adaptations : adaptations // ignore: cast_nullable_to_non_nullable
as List<CulinaryAdaptationDto>,explanation: null == explanation ? _self.explanation : explanation // ignore: cast_nullable_to_non_nullable
as String,provider: null == provider ? _self.provider : provider // ignore: cast_nullable_to_non_nullable
as String,statusBadge: null == statusBadge ? _self.statusBadge : statusBadge // ignore: cast_nullable_to_non_nullable
as String,modelVersion: null == modelVersion ? _self.modelVersion : modelVersion // ignore: cast_nullable_to_non_nullable
as String,dish: freezed == dish ? _self.dish : dish // ignore: cast_nullable_to_non_nullable
as DishDto?,
  ));
}

/// Create a copy of RecommendationItemDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$RecommendationRankingFeaturesDtoCopyWith<$Res> get rankingFeatures {
  
  return $RecommendationRankingFeaturesDtoCopyWith<$Res>(_self.rankingFeatures, (value) {
    return _then(_self.copyWith(rankingFeatures: value));
  });
}/// Create a copy of RecommendationItemDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$RecommendationScoreComponentsDtoCopyWith<$Res> get scoreComponents {
  
  return $RecommendationScoreComponentsDtoCopyWith<$Res>(_self.scoreComponents, (value) {
    return _then(_self.copyWith(scoreComponents: value));
  });
}/// Create a copy of RecommendationItemDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DishDtoCopyWith<$Res>? get dish {
    if (_self.dish == null) {
    return null;
  }

  return $DishDtoCopyWith<$Res>(_self.dish!, (value) {
    return _then(_self.copyWith(dish: value));
  });
}
}

/// @nodoc
mixin _$RecommendationListResponseDto {

@JsonKey(fromJson: _asStringMap) Map<String, dynamic> get request;@JsonKey(name: 'contract_version') String get contractVersion;@JsonKey(name: 'model_version') String get modelVersion;@JsonKey(name: 'catalog_revision') String get catalogRevision;@JsonKey(name: 'ranker_model') String get rankerModel; RecommendationTimingsDto get timings; MockRecommendationAnalysisDto get analysis; List<RecommendationItemDto> get items; List<String> get warnings;@JsonKey(name: 'safety_diagnostic') Map<String, dynamic>? get safetyDiagnostic;
/// Create a copy of RecommendationListResponseDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RecommendationListResponseDtoCopyWith<RecommendationListResponseDto> get copyWith => _$RecommendationListResponseDtoCopyWithImpl<RecommendationListResponseDto>(this as RecommendationListResponseDto, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RecommendationListResponseDto&&const DeepCollectionEquality().equals(other.request, request)&&(identical(other.contractVersion, contractVersion) || other.contractVersion == contractVersion)&&(identical(other.modelVersion, modelVersion) || other.modelVersion == modelVersion)&&(identical(other.catalogRevision, catalogRevision) || other.catalogRevision == catalogRevision)&&(identical(other.rankerModel, rankerModel) || other.rankerModel == rankerModel)&&(identical(other.timings, timings) || other.timings == timings)&&(identical(other.analysis, analysis) || other.analysis == analysis)&&const DeepCollectionEquality().equals(other.items, items)&&const DeepCollectionEquality().equals(other.warnings, warnings)&&const DeepCollectionEquality().equals(other.safetyDiagnostic, safetyDiagnostic));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(request),contractVersion,modelVersion,catalogRevision,rankerModel,timings,analysis,const DeepCollectionEquality().hash(items),const DeepCollectionEquality().hash(warnings),const DeepCollectionEquality().hash(safetyDiagnostic));

@override
String toString() {
  return 'RecommendationListResponseDto(request: $request, contractVersion: $contractVersion, modelVersion: $modelVersion, catalogRevision: $catalogRevision, rankerModel: $rankerModel, timings: $timings, analysis: $analysis, items: $items, warnings: $warnings, safetyDiagnostic: $safetyDiagnostic)';
}


}

/// @nodoc
abstract mixin class $RecommendationListResponseDtoCopyWith<$Res>  {
  factory $RecommendationListResponseDtoCopyWith(RecommendationListResponseDto value, $Res Function(RecommendationListResponseDto) _then) = _$RecommendationListResponseDtoCopyWithImpl;
@useResult
$Res call({
@JsonKey(fromJson: _asStringMap) Map<String, dynamic> request,@JsonKey(name: 'contract_version') String contractVersion,@JsonKey(name: 'model_version') String modelVersion,@JsonKey(name: 'catalog_revision') String catalogRevision,@JsonKey(name: 'ranker_model') String rankerModel, RecommendationTimingsDto timings, MockRecommendationAnalysisDto analysis, List<RecommendationItemDto> items, List<String> warnings,@JsonKey(name: 'safety_diagnostic') Map<String, dynamic>? safetyDiagnostic
});


$RecommendationTimingsDtoCopyWith<$Res> get timings;$MockRecommendationAnalysisDtoCopyWith<$Res> get analysis;

}
/// @nodoc
class _$RecommendationListResponseDtoCopyWithImpl<$Res>
    implements $RecommendationListResponseDtoCopyWith<$Res> {
  _$RecommendationListResponseDtoCopyWithImpl(this._self, this._then);

  final RecommendationListResponseDto _self;
  final $Res Function(RecommendationListResponseDto) _then;

/// Create a copy of RecommendationListResponseDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? request = null,Object? contractVersion = null,Object? modelVersion = null,Object? catalogRevision = null,Object? rankerModel = null,Object? timings = null,Object? analysis = null,Object? items = null,Object? warnings = null,Object? safetyDiagnostic = freezed,}) {
  return _then(_self.copyWith(
request: null == request ? _self.request : request // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,contractVersion: null == contractVersion ? _self.contractVersion : contractVersion // ignore: cast_nullable_to_non_nullable
as String,modelVersion: null == modelVersion ? _self.modelVersion : modelVersion // ignore: cast_nullable_to_non_nullable
as String,catalogRevision: null == catalogRevision ? _self.catalogRevision : catalogRevision // ignore: cast_nullable_to_non_nullable
as String,rankerModel: null == rankerModel ? _self.rankerModel : rankerModel // ignore: cast_nullable_to_non_nullable
as String,timings: null == timings ? _self.timings : timings // ignore: cast_nullable_to_non_nullable
as RecommendationTimingsDto,analysis: null == analysis ? _self.analysis : analysis // ignore: cast_nullable_to_non_nullable
as MockRecommendationAnalysisDto,items: null == items ? _self.items : items // ignore: cast_nullable_to_non_nullable
as List<RecommendationItemDto>,warnings: null == warnings ? _self.warnings : warnings // ignore: cast_nullable_to_non_nullable
as List<String>,safetyDiagnostic: freezed == safetyDiagnostic ? _self.safetyDiagnostic : safetyDiagnostic // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,
  ));
}
/// Create a copy of RecommendationListResponseDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$RecommendationTimingsDtoCopyWith<$Res> get timings {
  
  return $RecommendationTimingsDtoCopyWith<$Res>(_self.timings, (value) {
    return _then(_self.copyWith(timings: value));
  });
}/// Create a copy of RecommendationListResponseDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MockRecommendationAnalysisDtoCopyWith<$Res> get analysis {
  
  return $MockRecommendationAnalysisDtoCopyWith<$Res>(_self.analysis, (value) {
    return _then(_self.copyWith(analysis: value));
  });
}
}


/// Adds pattern-matching-related methods to [RecommendationListResponseDto].
extension RecommendationListResponseDtoPatterns on RecommendationListResponseDto {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _RecommendationListResponseDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _RecommendationListResponseDto() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _RecommendationListResponseDto value)  $default,){
final _that = this;
switch (_that) {
case _RecommendationListResponseDto():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _RecommendationListResponseDto value)?  $default,){
final _that = this;
switch (_that) {
case _RecommendationListResponseDto() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _asStringMap)  Map<String, dynamic> request, @JsonKey(name: 'contract_version')  String contractVersion, @JsonKey(name: 'model_version')  String modelVersion, @JsonKey(name: 'catalog_revision')  String catalogRevision, @JsonKey(name: 'ranker_model')  String rankerModel,  RecommendationTimingsDto timings,  MockRecommendationAnalysisDto analysis,  List<RecommendationItemDto> items,  List<String> warnings, @JsonKey(name: 'safety_diagnostic')  Map<String, dynamic>? safetyDiagnostic)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _RecommendationListResponseDto() when $default != null:
return $default(_that.request,_that.contractVersion,_that.modelVersion,_that.catalogRevision,_that.rankerModel,_that.timings,_that.analysis,_that.items,_that.warnings,_that.safetyDiagnostic);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _asStringMap)  Map<String, dynamic> request, @JsonKey(name: 'contract_version')  String contractVersion, @JsonKey(name: 'model_version')  String modelVersion, @JsonKey(name: 'catalog_revision')  String catalogRevision, @JsonKey(name: 'ranker_model')  String rankerModel,  RecommendationTimingsDto timings,  MockRecommendationAnalysisDto analysis,  List<RecommendationItemDto> items,  List<String> warnings, @JsonKey(name: 'safety_diagnostic')  Map<String, dynamic>? safetyDiagnostic)  $default,) {final _that = this;
switch (_that) {
case _RecommendationListResponseDto():
return $default(_that.request,_that.contractVersion,_that.modelVersion,_that.catalogRevision,_that.rankerModel,_that.timings,_that.analysis,_that.items,_that.warnings,_that.safetyDiagnostic);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(fromJson: _asStringMap)  Map<String, dynamic> request, @JsonKey(name: 'contract_version')  String contractVersion, @JsonKey(name: 'model_version')  String modelVersion, @JsonKey(name: 'catalog_revision')  String catalogRevision, @JsonKey(name: 'ranker_model')  String rankerModel,  RecommendationTimingsDto timings,  MockRecommendationAnalysisDto analysis,  List<RecommendationItemDto> items,  List<String> warnings, @JsonKey(name: 'safety_diagnostic')  Map<String, dynamic>? safetyDiagnostic)?  $default,) {final _that = this;
switch (_that) {
case _RecommendationListResponseDto() when $default != null:
return $default(_that.request,_that.contractVersion,_that.modelVersion,_that.catalogRevision,_that.rankerModel,_that.timings,_that.analysis,_that.items,_that.warnings,_that.safetyDiagnostic);case _:
  return null;

}
}

}

/// @nodoc


class _RecommendationListResponseDto extends RecommendationListResponseDto {
  const _RecommendationListResponseDto({@JsonKey(fromJson: _asStringMap) final  Map<String, dynamic> request = const <String, dynamic>{}, @JsonKey(name: 'contract_version') this.contractVersion = '', @JsonKey(name: 'model_version') this.modelVersion = '', @JsonKey(name: 'catalog_revision') this.catalogRevision = '', @JsonKey(name: 'ranker_model') this.rankerModel = '', this.timings = const RecommendationTimingsDto(), this.analysis = const MockRecommendationAnalysisDto(), final  List<RecommendationItemDto> items = const <RecommendationItemDto>[], final  List<String> warnings = const <String>[], @JsonKey(name: 'safety_diagnostic') final  Map<String, dynamic>? safetyDiagnostic}): _request = request,_items = items,_warnings = warnings,_safetyDiagnostic = safetyDiagnostic,super._();
  

 final  Map<String, dynamic> _request;
@override@JsonKey(fromJson: _asStringMap) Map<String, dynamic> get request {
  if (_request is EqualUnmodifiableMapView) return _request;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_request);
}

@override@JsonKey(name: 'contract_version') final  String contractVersion;
@override@JsonKey(name: 'model_version') final  String modelVersion;
@override@JsonKey(name: 'catalog_revision') final  String catalogRevision;
@override@JsonKey(name: 'ranker_model') final  String rankerModel;
@override@JsonKey() final  RecommendationTimingsDto timings;
@override@JsonKey() final  MockRecommendationAnalysisDto analysis;
 final  List<RecommendationItemDto> _items;
@override@JsonKey() List<RecommendationItemDto> get items {
  if (_items is EqualUnmodifiableListView) return _items;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_items);
}

 final  List<String> _warnings;
@override@JsonKey() List<String> get warnings {
  if (_warnings is EqualUnmodifiableListView) return _warnings;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_warnings);
}

 final  Map<String, dynamic>? _safetyDiagnostic;
@override@JsonKey(name: 'safety_diagnostic') Map<String, dynamic>? get safetyDiagnostic {
  final value = _safetyDiagnostic;
  if (value == null) return null;
  if (_safetyDiagnostic is EqualUnmodifiableMapView) return _safetyDiagnostic;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}


/// Create a copy of RecommendationListResponseDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$RecommendationListResponseDtoCopyWith<_RecommendationListResponseDto> get copyWith => __$RecommendationListResponseDtoCopyWithImpl<_RecommendationListResponseDto>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _RecommendationListResponseDto&&const DeepCollectionEquality().equals(other._request, _request)&&(identical(other.contractVersion, contractVersion) || other.contractVersion == contractVersion)&&(identical(other.modelVersion, modelVersion) || other.modelVersion == modelVersion)&&(identical(other.catalogRevision, catalogRevision) || other.catalogRevision == catalogRevision)&&(identical(other.rankerModel, rankerModel) || other.rankerModel == rankerModel)&&(identical(other.timings, timings) || other.timings == timings)&&(identical(other.analysis, analysis) || other.analysis == analysis)&&const DeepCollectionEquality().equals(other._items, _items)&&const DeepCollectionEquality().equals(other._warnings, _warnings)&&const DeepCollectionEquality().equals(other._safetyDiagnostic, _safetyDiagnostic));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_request),contractVersion,modelVersion,catalogRevision,rankerModel,timings,analysis,const DeepCollectionEquality().hash(_items),const DeepCollectionEquality().hash(_warnings),const DeepCollectionEquality().hash(_safetyDiagnostic));

@override
String toString() {
  return 'RecommendationListResponseDto(request: $request, contractVersion: $contractVersion, modelVersion: $modelVersion, catalogRevision: $catalogRevision, rankerModel: $rankerModel, timings: $timings, analysis: $analysis, items: $items, warnings: $warnings, safetyDiagnostic: $safetyDiagnostic)';
}


}

/// @nodoc
abstract mixin class _$RecommendationListResponseDtoCopyWith<$Res> implements $RecommendationListResponseDtoCopyWith<$Res> {
  factory _$RecommendationListResponseDtoCopyWith(_RecommendationListResponseDto value, $Res Function(_RecommendationListResponseDto) _then) = __$RecommendationListResponseDtoCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(fromJson: _asStringMap) Map<String, dynamic> request,@JsonKey(name: 'contract_version') String contractVersion,@JsonKey(name: 'model_version') String modelVersion,@JsonKey(name: 'catalog_revision') String catalogRevision,@JsonKey(name: 'ranker_model') String rankerModel, RecommendationTimingsDto timings, MockRecommendationAnalysisDto analysis, List<RecommendationItemDto> items, List<String> warnings,@JsonKey(name: 'safety_diagnostic') Map<String, dynamic>? safetyDiagnostic
});


@override $RecommendationTimingsDtoCopyWith<$Res> get timings;@override $MockRecommendationAnalysisDtoCopyWith<$Res> get analysis;

}
/// @nodoc
class __$RecommendationListResponseDtoCopyWithImpl<$Res>
    implements _$RecommendationListResponseDtoCopyWith<$Res> {
  __$RecommendationListResponseDtoCopyWithImpl(this._self, this._then);

  final _RecommendationListResponseDto _self;
  final $Res Function(_RecommendationListResponseDto) _then;

/// Create a copy of RecommendationListResponseDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? request = null,Object? contractVersion = null,Object? modelVersion = null,Object? catalogRevision = null,Object? rankerModel = null,Object? timings = null,Object? analysis = null,Object? items = null,Object? warnings = null,Object? safetyDiagnostic = freezed,}) {
  return _then(_RecommendationListResponseDto(
request: null == request ? _self._request : request // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,contractVersion: null == contractVersion ? _self.contractVersion : contractVersion // ignore: cast_nullable_to_non_nullable
as String,modelVersion: null == modelVersion ? _self.modelVersion : modelVersion // ignore: cast_nullable_to_non_nullable
as String,catalogRevision: null == catalogRevision ? _self.catalogRevision : catalogRevision // ignore: cast_nullable_to_non_nullable
as String,rankerModel: null == rankerModel ? _self.rankerModel : rankerModel // ignore: cast_nullable_to_non_nullable
as String,timings: null == timings ? _self.timings : timings // ignore: cast_nullable_to_non_nullable
as RecommendationTimingsDto,analysis: null == analysis ? _self.analysis : analysis // ignore: cast_nullable_to_non_nullable
as MockRecommendationAnalysisDto,items: null == items ? _self._items : items // ignore: cast_nullable_to_non_nullable
as List<RecommendationItemDto>,warnings: null == warnings ? _self._warnings : warnings // ignore: cast_nullable_to_non_nullable
as List<String>,safetyDiagnostic: freezed == safetyDiagnostic ? _self._safetyDiagnostic : safetyDiagnostic // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,
  ));
}

/// Create a copy of RecommendationListResponseDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$RecommendationTimingsDtoCopyWith<$Res> get timings {
  
  return $RecommendationTimingsDtoCopyWith<$Res>(_self.timings, (value) {
    return _then(_self.copyWith(timings: value));
  });
}/// Create a copy of RecommendationListResponseDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MockRecommendationAnalysisDtoCopyWith<$Res> get analysis {
  
  return $MockRecommendationAnalysisDtoCopyWith<$Res>(_self.analysis, (value) {
    return _then(_self.copyWith(analysis: value));
  });
}
}

// dart format on
