// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'meal_plan_profile.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$BiometricsProfile {

 BiologicalSex get sex; int get age; int get heightCm; int get weightKg; ActivityLevel get activityLevel;
/// Create a copy of BiometricsProfile
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BiometricsProfileCopyWith<BiometricsProfile> get copyWith => _$BiometricsProfileCopyWithImpl<BiometricsProfile>(this as BiometricsProfile, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BiometricsProfile&&(identical(other.sex, sex) || other.sex == sex)&&(identical(other.age, age) || other.age == age)&&(identical(other.heightCm, heightCm) || other.heightCm == heightCm)&&(identical(other.weightKg, weightKg) || other.weightKg == weightKg)&&(identical(other.activityLevel, activityLevel) || other.activityLevel == activityLevel));
}


@override
int get hashCode => Object.hash(runtimeType,sex,age,heightCm,weightKg,activityLevel);

@override
String toString() {
  return 'BiometricsProfile(sex: $sex, age: $age, heightCm: $heightCm, weightKg: $weightKg, activityLevel: $activityLevel)';
}


}

/// @nodoc
abstract mixin class $BiometricsProfileCopyWith<$Res>  {
  factory $BiometricsProfileCopyWith(BiometricsProfile value, $Res Function(BiometricsProfile) _then) = _$BiometricsProfileCopyWithImpl;
@useResult
$Res call({
 BiologicalSex sex, int age, int heightCm, int weightKg, ActivityLevel activityLevel
});




}
/// @nodoc
class _$BiometricsProfileCopyWithImpl<$Res>
    implements $BiometricsProfileCopyWith<$Res> {
  _$BiometricsProfileCopyWithImpl(this._self, this._then);

  final BiometricsProfile _self;
  final $Res Function(BiometricsProfile) _then;

/// Create a copy of BiometricsProfile
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? sex = null,Object? age = null,Object? heightCm = null,Object? weightKg = null,Object? activityLevel = null,}) {
  return _then(_self.copyWith(
sex: null == sex ? _self.sex : sex // ignore: cast_nullable_to_non_nullable
as BiologicalSex,age: null == age ? _self.age : age // ignore: cast_nullable_to_non_nullable
as int,heightCm: null == heightCm ? _self.heightCm : heightCm // ignore: cast_nullable_to_non_nullable
as int,weightKg: null == weightKg ? _self.weightKg : weightKg // ignore: cast_nullable_to_non_nullable
as int,activityLevel: null == activityLevel ? _self.activityLevel : activityLevel // ignore: cast_nullable_to_non_nullable
as ActivityLevel,
  ));
}

}


/// Adds pattern-matching-related methods to [BiometricsProfile].
extension BiometricsProfilePatterns on BiometricsProfile {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BiometricsProfile value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BiometricsProfile() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BiometricsProfile value)  $default,){
final _that = this;
switch (_that) {
case _BiometricsProfile():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BiometricsProfile value)?  $default,){
final _that = this;
switch (_that) {
case _BiometricsProfile() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( BiologicalSex sex,  int age,  int heightCm,  int weightKg,  ActivityLevel activityLevel)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BiometricsProfile() when $default != null:
return $default(_that.sex,_that.age,_that.heightCm,_that.weightKg,_that.activityLevel);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( BiologicalSex sex,  int age,  int heightCm,  int weightKg,  ActivityLevel activityLevel)  $default,) {final _that = this;
switch (_that) {
case _BiometricsProfile():
return $default(_that.sex,_that.age,_that.heightCm,_that.weightKg,_that.activityLevel);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( BiologicalSex sex,  int age,  int heightCm,  int weightKg,  ActivityLevel activityLevel)?  $default,) {final _that = this;
switch (_that) {
case _BiometricsProfile() when $default != null:
return $default(_that.sex,_that.age,_that.heightCm,_that.weightKg,_that.activityLevel);case _:
  return null;

}
}

}

/// @nodoc


class _BiometricsProfile extends BiometricsProfile {
  const _BiometricsProfile({this.sex = BiologicalSex.male, this.age = 25, this.heightCm = 168, this.weightKg = 62, this.activityLevel = ActivityLevel.lightlyActive}): super._();
  

@override@JsonKey() final  BiologicalSex sex;
@override@JsonKey() final  int age;
@override@JsonKey() final  int heightCm;
@override@JsonKey() final  int weightKg;
@override@JsonKey() final  ActivityLevel activityLevel;

/// Create a copy of BiometricsProfile
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BiometricsProfileCopyWith<_BiometricsProfile> get copyWith => __$BiometricsProfileCopyWithImpl<_BiometricsProfile>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _BiometricsProfile&&(identical(other.sex, sex) || other.sex == sex)&&(identical(other.age, age) || other.age == age)&&(identical(other.heightCm, heightCm) || other.heightCm == heightCm)&&(identical(other.weightKg, weightKg) || other.weightKg == weightKg)&&(identical(other.activityLevel, activityLevel) || other.activityLevel == activityLevel));
}


@override
int get hashCode => Object.hash(runtimeType,sex,age,heightCm,weightKg,activityLevel);

@override
String toString() {
  return 'BiometricsProfile(sex: $sex, age: $age, heightCm: $heightCm, weightKg: $weightKg, activityLevel: $activityLevel)';
}


}

/// @nodoc
abstract mixin class _$BiometricsProfileCopyWith<$Res> implements $BiometricsProfileCopyWith<$Res> {
  factory _$BiometricsProfileCopyWith(_BiometricsProfile value, $Res Function(_BiometricsProfile) _then) = __$BiometricsProfileCopyWithImpl;
@override @useResult
$Res call({
 BiologicalSex sex, int age, int heightCm, int weightKg, ActivityLevel activityLevel
});




}
/// @nodoc
class __$BiometricsProfileCopyWithImpl<$Res>
    implements _$BiometricsProfileCopyWith<$Res> {
  __$BiometricsProfileCopyWithImpl(this._self, this._then);

  final _BiometricsProfile _self;
  final $Res Function(_BiometricsProfile) _then;

/// Create a copy of BiometricsProfile
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? sex = null,Object? age = null,Object? heightCm = null,Object? weightKg = null,Object? activityLevel = null,}) {
  return _then(_BiometricsProfile(
sex: null == sex ? _self.sex : sex // ignore: cast_nullable_to_non_nullable
as BiologicalSex,age: null == age ? _self.age : age // ignore: cast_nullable_to_non_nullable
as int,heightCm: null == heightCm ? _self.heightCm : heightCm // ignore: cast_nullable_to_non_nullable
as int,weightKg: null == weightKg ? _self.weightKg : weightKg // ignore: cast_nullable_to_non_nullable
as int,activityLevel: null == activityLevel ? _self.activityLevel : activityLevel // ignore: cast_nullable_to_non_nullable
as ActivityLevel,
  ));
}


}

/// @nodoc
mixin _$NutritionTargets {

 int get dailyKcal; int get dailyProteinG; bool get isCustomOverride;
/// Create a copy of NutritionTargets
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$NutritionTargetsCopyWith<NutritionTargets> get copyWith => _$NutritionTargetsCopyWithImpl<NutritionTargets>(this as NutritionTargets, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is NutritionTargets&&(identical(other.dailyKcal, dailyKcal) || other.dailyKcal == dailyKcal)&&(identical(other.dailyProteinG, dailyProteinG) || other.dailyProteinG == dailyProteinG)&&(identical(other.isCustomOverride, isCustomOverride) || other.isCustomOverride == isCustomOverride));
}


@override
int get hashCode => Object.hash(runtimeType,dailyKcal,dailyProteinG,isCustomOverride);

@override
String toString() {
  return 'NutritionTargets(dailyKcal: $dailyKcal, dailyProteinG: $dailyProteinG, isCustomOverride: $isCustomOverride)';
}


}

/// @nodoc
abstract mixin class $NutritionTargetsCopyWith<$Res>  {
  factory $NutritionTargetsCopyWith(NutritionTargets value, $Res Function(NutritionTargets) _then) = _$NutritionTargetsCopyWithImpl;
@useResult
$Res call({
 int dailyKcal, int dailyProteinG, bool isCustomOverride
});




}
/// @nodoc
class _$NutritionTargetsCopyWithImpl<$Res>
    implements $NutritionTargetsCopyWith<$Res> {
  _$NutritionTargetsCopyWithImpl(this._self, this._then);

  final NutritionTargets _self;
  final $Res Function(NutritionTargets) _then;

/// Create a copy of NutritionTargets
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? dailyKcal = null,Object? dailyProteinG = null,Object? isCustomOverride = null,}) {
  return _then(_self.copyWith(
dailyKcal: null == dailyKcal ? _self.dailyKcal : dailyKcal // ignore: cast_nullable_to_non_nullable
as int,dailyProteinG: null == dailyProteinG ? _self.dailyProteinG : dailyProteinG // ignore: cast_nullable_to_non_nullable
as int,isCustomOverride: null == isCustomOverride ? _self.isCustomOverride : isCustomOverride // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [NutritionTargets].
extension NutritionTargetsPatterns on NutritionTargets {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _NutritionTargets value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _NutritionTargets() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _NutritionTargets value)  $default,){
final _that = this;
switch (_that) {
case _NutritionTargets():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _NutritionTargets value)?  $default,){
final _that = this;
switch (_that) {
case _NutritionTargets() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int dailyKcal,  int dailyProteinG,  bool isCustomOverride)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _NutritionTargets() when $default != null:
return $default(_that.dailyKcal,_that.dailyProteinG,_that.isCustomOverride);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int dailyKcal,  int dailyProteinG,  bool isCustomOverride)  $default,) {final _that = this;
switch (_that) {
case _NutritionTargets():
return $default(_that.dailyKcal,_that.dailyProteinG,_that.isCustomOverride);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int dailyKcal,  int dailyProteinG,  bool isCustomOverride)?  $default,) {final _that = this;
switch (_that) {
case _NutritionTargets() when $default != null:
return $default(_that.dailyKcal,_that.dailyProteinG,_that.isCustomOverride);case _:
  return null;

}
}

}

/// @nodoc


class _NutritionTargets extends NutritionTargets {
  const _NutritionTargets({this.dailyKcal = 1850, this.dailyProteinG = 110, this.isCustomOverride = false}): super._();
  

@override@JsonKey() final  int dailyKcal;
@override@JsonKey() final  int dailyProteinG;
@override@JsonKey() final  bool isCustomOverride;

/// Create a copy of NutritionTargets
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$NutritionTargetsCopyWith<_NutritionTargets> get copyWith => __$NutritionTargetsCopyWithImpl<_NutritionTargets>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _NutritionTargets&&(identical(other.dailyKcal, dailyKcal) || other.dailyKcal == dailyKcal)&&(identical(other.dailyProteinG, dailyProteinG) || other.dailyProteinG == dailyProteinG)&&(identical(other.isCustomOverride, isCustomOverride) || other.isCustomOverride == isCustomOverride));
}


@override
int get hashCode => Object.hash(runtimeType,dailyKcal,dailyProteinG,isCustomOverride);

@override
String toString() {
  return 'NutritionTargets(dailyKcal: $dailyKcal, dailyProteinG: $dailyProteinG, isCustomOverride: $isCustomOverride)';
}


}

/// @nodoc
abstract mixin class _$NutritionTargetsCopyWith<$Res> implements $NutritionTargetsCopyWith<$Res> {
  factory _$NutritionTargetsCopyWith(_NutritionTargets value, $Res Function(_NutritionTargets) _then) = __$NutritionTargetsCopyWithImpl;
@override @useResult
$Res call({
 int dailyKcal, int dailyProteinG, bool isCustomOverride
});




}
/// @nodoc
class __$NutritionTargetsCopyWithImpl<$Res>
    implements _$NutritionTargetsCopyWith<$Res> {
  __$NutritionTargetsCopyWithImpl(this._self, this._then);

  final _NutritionTargets _self;
  final $Res Function(_NutritionTargets) _then;

/// Create a copy of NutritionTargets
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? dailyKcal = null,Object? dailyProteinG = null,Object? isCustomOverride = null,}) {
  return _then(_NutritionTargets(
dailyKcal: null == dailyKcal ? _self.dailyKcal : dailyKcal // ignore: cast_nullable_to_non_nullable
as int,dailyProteinG: null == dailyProteinG ? _self.dailyProteinG : dailyProteinG // ignore: cast_nullable_to_non_nullable
as int,isCustomOverride: null == isCustomOverride ? _self.isCustomOverride : isCustomOverride // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc
mixin _$MealPlanSchedule {

 List<String> get mealSlots; BreakfastOffReason get breakfastOffReason; LunchStyle get lunchStyle; bool get includeMorningSnack; bool get includeAfternoonSnack; List<int> get plannedWeekdays; Map<String, List<String>> get skippedSlotsByWeekday; RepeatPreference get repeatPreference; int get startOffsetDays;
/// Create a copy of MealPlanSchedule
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MealPlanScheduleCopyWith<MealPlanSchedule> get copyWith => _$MealPlanScheduleCopyWithImpl<MealPlanSchedule>(this as MealPlanSchedule, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MealPlanSchedule&&const DeepCollectionEquality().equals(other.mealSlots, mealSlots)&&(identical(other.breakfastOffReason, breakfastOffReason) || other.breakfastOffReason == breakfastOffReason)&&(identical(other.lunchStyle, lunchStyle) || other.lunchStyle == lunchStyle)&&(identical(other.includeMorningSnack, includeMorningSnack) || other.includeMorningSnack == includeMorningSnack)&&(identical(other.includeAfternoonSnack, includeAfternoonSnack) || other.includeAfternoonSnack == includeAfternoonSnack)&&const DeepCollectionEquality().equals(other.plannedWeekdays, plannedWeekdays)&&const DeepCollectionEquality().equals(other.skippedSlotsByWeekday, skippedSlotsByWeekday)&&(identical(other.repeatPreference, repeatPreference) || other.repeatPreference == repeatPreference)&&(identical(other.startOffsetDays, startOffsetDays) || other.startOffsetDays == startOffsetDays));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(mealSlots),breakfastOffReason,lunchStyle,includeMorningSnack,includeAfternoonSnack,const DeepCollectionEquality().hash(plannedWeekdays),const DeepCollectionEquality().hash(skippedSlotsByWeekday),repeatPreference,startOffsetDays);

@override
String toString() {
  return 'MealPlanSchedule(mealSlots: $mealSlots, breakfastOffReason: $breakfastOffReason, lunchStyle: $lunchStyle, includeMorningSnack: $includeMorningSnack, includeAfternoonSnack: $includeAfternoonSnack, plannedWeekdays: $plannedWeekdays, skippedSlotsByWeekday: $skippedSlotsByWeekday, repeatPreference: $repeatPreference, startOffsetDays: $startOffsetDays)';
}


}

/// @nodoc
abstract mixin class $MealPlanScheduleCopyWith<$Res>  {
  factory $MealPlanScheduleCopyWith(MealPlanSchedule value, $Res Function(MealPlanSchedule) _then) = _$MealPlanScheduleCopyWithImpl;
@useResult
$Res call({
 List<String> mealSlots, BreakfastOffReason breakfastOffReason, LunchStyle lunchStyle, bool includeMorningSnack, bool includeAfternoonSnack, List<int> plannedWeekdays, Map<String, List<String>> skippedSlotsByWeekday, RepeatPreference repeatPreference, int startOffsetDays
});




}
/// @nodoc
class _$MealPlanScheduleCopyWithImpl<$Res>
    implements $MealPlanScheduleCopyWith<$Res> {
  _$MealPlanScheduleCopyWithImpl(this._self, this._then);

  final MealPlanSchedule _self;
  final $Res Function(MealPlanSchedule) _then;

/// Create a copy of MealPlanSchedule
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? mealSlots = null,Object? breakfastOffReason = null,Object? lunchStyle = null,Object? includeMorningSnack = null,Object? includeAfternoonSnack = null,Object? plannedWeekdays = null,Object? skippedSlotsByWeekday = null,Object? repeatPreference = null,Object? startOffsetDays = null,}) {
  return _then(_self.copyWith(
mealSlots: null == mealSlots ? _self.mealSlots : mealSlots // ignore: cast_nullable_to_non_nullable
as List<String>,breakfastOffReason: null == breakfastOffReason ? _self.breakfastOffReason : breakfastOffReason // ignore: cast_nullable_to_non_nullable
as BreakfastOffReason,lunchStyle: null == lunchStyle ? _self.lunchStyle : lunchStyle // ignore: cast_nullable_to_non_nullable
as LunchStyle,includeMorningSnack: null == includeMorningSnack ? _self.includeMorningSnack : includeMorningSnack // ignore: cast_nullable_to_non_nullable
as bool,includeAfternoonSnack: null == includeAfternoonSnack ? _self.includeAfternoonSnack : includeAfternoonSnack // ignore: cast_nullable_to_non_nullable
as bool,plannedWeekdays: null == plannedWeekdays ? _self.plannedWeekdays : plannedWeekdays // ignore: cast_nullable_to_non_nullable
as List<int>,skippedSlotsByWeekday: null == skippedSlotsByWeekday ? _self.skippedSlotsByWeekday : skippedSlotsByWeekday // ignore: cast_nullable_to_non_nullable
as Map<String, List<String>>,repeatPreference: null == repeatPreference ? _self.repeatPreference : repeatPreference // ignore: cast_nullable_to_non_nullable
as RepeatPreference,startOffsetDays: null == startOffsetDays ? _self.startOffsetDays : startOffsetDays // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [MealPlanSchedule].
extension MealPlanSchedulePatterns on MealPlanSchedule {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MealPlanSchedule value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MealPlanSchedule() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MealPlanSchedule value)  $default,){
final _that = this;
switch (_that) {
case _MealPlanSchedule():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MealPlanSchedule value)?  $default,){
final _that = this;
switch (_that) {
case _MealPlanSchedule() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<String> mealSlots,  BreakfastOffReason breakfastOffReason,  LunchStyle lunchStyle,  bool includeMorningSnack,  bool includeAfternoonSnack,  List<int> plannedWeekdays,  Map<String, List<String>> skippedSlotsByWeekday,  RepeatPreference repeatPreference,  int startOffsetDays)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MealPlanSchedule() when $default != null:
return $default(_that.mealSlots,_that.breakfastOffReason,_that.lunchStyle,_that.includeMorningSnack,_that.includeAfternoonSnack,_that.plannedWeekdays,_that.skippedSlotsByWeekday,_that.repeatPreference,_that.startOffsetDays);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<String> mealSlots,  BreakfastOffReason breakfastOffReason,  LunchStyle lunchStyle,  bool includeMorningSnack,  bool includeAfternoonSnack,  List<int> plannedWeekdays,  Map<String, List<String>> skippedSlotsByWeekday,  RepeatPreference repeatPreference,  int startOffsetDays)  $default,) {final _that = this;
switch (_that) {
case _MealPlanSchedule():
return $default(_that.mealSlots,_that.breakfastOffReason,_that.lunchStyle,_that.includeMorningSnack,_that.includeAfternoonSnack,_that.plannedWeekdays,_that.skippedSlotsByWeekday,_that.repeatPreference,_that.startOffsetDays);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<String> mealSlots,  BreakfastOffReason breakfastOffReason,  LunchStyle lunchStyle,  bool includeMorningSnack,  bool includeAfternoonSnack,  List<int> plannedWeekdays,  Map<String, List<String>> skippedSlotsByWeekday,  RepeatPreference repeatPreference,  int startOffsetDays)?  $default,) {final _that = this;
switch (_that) {
case _MealPlanSchedule() when $default != null:
return $default(_that.mealSlots,_that.breakfastOffReason,_that.lunchStyle,_that.includeMorningSnack,_that.includeAfternoonSnack,_that.plannedWeekdays,_that.skippedSlotsByWeekday,_that.repeatPreference,_that.startOffsetDays);case _:
  return null;

}
}

}

/// @nodoc


class _MealPlanSchedule extends MealPlanSchedule {
  const _MealPlanSchedule({final  List<String> mealSlots = const <String>['LUNCH', 'DINNER'], this.breakfastOffReason = BreakfastOffReason.skip, this.lunchStyle = LunchStyle.warm, this.includeMorningSnack = false, this.includeAfternoonSnack = false, final  List<int> plannedWeekdays = const <int>[1, 2, 3, 4, 5, 6, 7], final  Map<String, List<String>> skippedSlotsByWeekday = const <String, List<String>>{}, this.repeatPreference = RepeatPreference.balanced, this.startOffsetDays = 1}): _mealSlots = mealSlots,_plannedWeekdays = plannedWeekdays,_skippedSlotsByWeekday = skippedSlotsByWeekday,super._();
  

 final  List<String> _mealSlots;
@override@JsonKey() List<String> get mealSlots {
  if (_mealSlots is EqualUnmodifiableListView) return _mealSlots;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_mealSlots);
}

@override@JsonKey() final  BreakfastOffReason breakfastOffReason;
@override@JsonKey() final  LunchStyle lunchStyle;
@override@JsonKey() final  bool includeMorningSnack;
@override@JsonKey() final  bool includeAfternoonSnack;
 final  List<int> _plannedWeekdays;
@override@JsonKey() List<int> get plannedWeekdays {
  if (_plannedWeekdays is EqualUnmodifiableListView) return _plannedWeekdays;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_plannedWeekdays);
}

 final  Map<String, List<String>> _skippedSlotsByWeekday;
@override@JsonKey() Map<String, List<String>> get skippedSlotsByWeekday {
  if (_skippedSlotsByWeekday is EqualUnmodifiableMapView) return _skippedSlotsByWeekday;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_skippedSlotsByWeekday);
}

@override@JsonKey() final  RepeatPreference repeatPreference;
@override@JsonKey() final  int startOffsetDays;

/// Create a copy of MealPlanSchedule
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MealPlanScheduleCopyWith<_MealPlanSchedule> get copyWith => __$MealPlanScheduleCopyWithImpl<_MealPlanSchedule>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _MealPlanSchedule&&const DeepCollectionEquality().equals(other._mealSlots, _mealSlots)&&(identical(other.breakfastOffReason, breakfastOffReason) || other.breakfastOffReason == breakfastOffReason)&&(identical(other.lunchStyle, lunchStyle) || other.lunchStyle == lunchStyle)&&(identical(other.includeMorningSnack, includeMorningSnack) || other.includeMorningSnack == includeMorningSnack)&&(identical(other.includeAfternoonSnack, includeAfternoonSnack) || other.includeAfternoonSnack == includeAfternoonSnack)&&const DeepCollectionEquality().equals(other._plannedWeekdays, _plannedWeekdays)&&const DeepCollectionEquality().equals(other._skippedSlotsByWeekday, _skippedSlotsByWeekday)&&(identical(other.repeatPreference, repeatPreference) || other.repeatPreference == repeatPreference)&&(identical(other.startOffsetDays, startOffsetDays) || other.startOffsetDays == startOffsetDays));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_mealSlots),breakfastOffReason,lunchStyle,includeMorningSnack,includeAfternoonSnack,const DeepCollectionEquality().hash(_plannedWeekdays),const DeepCollectionEquality().hash(_skippedSlotsByWeekday),repeatPreference,startOffsetDays);

@override
String toString() {
  return 'MealPlanSchedule(mealSlots: $mealSlots, breakfastOffReason: $breakfastOffReason, lunchStyle: $lunchStyle, includeMorningSnack: $includeMorningSnack, includeAfternoonSnack: $includeAfternoonSnack, plannedWeekdays: $plannedWeekdays, skippedSlotsByWeekday: $skippedSlotsByWeekday, repeatPreference: $repeatPreference, startOffsetDays: $startOffsetDays)';
}


}

/// @nodoc
abstract mixin class _$MealPlanScheduleCopyWith<$Res> implements $MealPlanScheduleCopyWith<$Res> {
  factory _$MealPlanScheduleCopyWith(_MealPlanSchedule value, $Res Function(_MealPlanSchedule) _then) = __$MealPlanScheduleCopyWithImpl;
@override @useResult
$Res call({
 List<String> mealSlots, BreakfastOffReason breakfastOffReason, LunchStyle lunchStyle, bool includeMorningSnack, bool includeAfternoonSnack, List<int> plannedWeekdays, Map<String, List<String>> skippedSlotsByWeekday, RepeatPreference repeatPreference, int startOffsetDays
});




}
/// @nodoc
class __$MealPlanScheduleCopyWithImpl<$Res>
    implements _$MealPlanScheduleCopyWith<$Res> {
  __$MealPlanScheduleCopyWithImpl(this._self, this._then);

  final _MealPlanSchedule _self;
  final $Res Function(_MealPlanSchedule) _then;

/// Create a copy of MealPlanSchedule
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? mealSlots = null,Object? breakfastOffReason = null,Object? lunchStyle = null,Object? includeMorningSnack = null,Object? includeAfternoonSnack = null,Object? plannedWeekdays = null,Object? skippedSlotsByWeekday = null,Object? repeatPreference = null,Object? startOffsetDays = null,}) {
  return _then(_MealPlanSchedule(
mealSlots: null == mealSlots ? _self._mealSlots : mealSlots // ignore: cast_nullable_to_non_nullable
as List<String>,breakfastOffReason: null == breakfastOffReason ? _self.breakfastOffReason : breakfastOffReason // ignore: cast_nullable_to_non_nullable
as BreakfastOffReason,lunchStyle: null == lunchStyle ? _self.lunchStyle : lunchStyle // ignore: cast_nullable_to_non_nullable
as LunchStyle,includeMorningSnack: null == includeMorningSnack ? _self.includeMorningSnack : includeMorningSnack // ignore: cast_nullable_to_non_nullable
as bool,includeAfternoonSnack: null == includeAfternoonSnack ? _self.includeAfternoonSnack : includeAfternoonSnack // ignore: cast_nullable_to_non_nullable
as bool,plannedWeekdays: null == plannedWeekdays ? _self._plannedWeekdays : plannedWeekdays // ignore: cast_nullable_to_non_nullable
as List<int>,skippedSlotsByWeekday: null == skippedSlotsByWeekday ? _self._skippedSlotsByWeekday : skippedSlotsByWeekday // ignore: cast_nullable_to_non_nullable
as Map<String, List<String>>,repeatPreference: null == repeatPreference ? _self.repeatPreference : repeatPreference // ignore: cast_nullable_to_non_nullable
as RepeatPreference,startOffsetDays: null == startOffsetDays ? _self.startOffsetDays : startOffsetDays // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc
mixin _$MealPlanProfile {

 bool get completed; DateTime? get completedAt; String get mode; BiometricsProfile get biometrics; NutritionTargets get targets; MealPlanSchedule get schedule;
/// Create a copy of MealPlanProfile
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MealPlanProfileCopyWith<MealPlanProfile> get copyWith => _$MealPlanProfileCopyWithImpl<MealPlanProfile>(this as MealPlanProfile, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MealPlanProfile&&(identical(other.completed, completed) || other.completed == completed)&&(identical(other.completedAt, completedAt) || other.completedAt == completedAt)&&(identical(other.mode, mode) || other.mode == mode)&&(identical(other.biometrics, biometrics) || other.biometrics == biometrics)&&(identical(other.targets, targets) || other.targets == targets)&&(identical(other.schedule, schedule) || other.schedule == schedule));
}


@override
int get hashCode => Object.hash(runtimeType,completed,completedAt,mode,biometrics,targets,schedule);

@override
String toString() {
  return 'MealPlanProfile(completed: $completed, completedAt: $completedAt, mode: $mode, biometrics: $biometrics, targets: $targets, schedule: $schedule)';
}


}

/// @nodoc
abstract mixin class $MealPlanProfileCopyWith<$Res>  {
  factory $MealPlanProfileCopyWith(MealPlanProfile value, $Res Function(MealPlanProfile) _then) = _$MealPlanProfileCopyWithImpl;
@useResult
$Res call({
 bool completed, DateTime? completedAt, String mode, BiometricsProfile biometrics, NutritionTargets targets, MealPlanSchedule schedule
});


$BiometricsProfileCopyWith<$Res> get biometrics;$NutritionTargetsCopyWith<$Res> get targets;$MealPlanScheduleCopyWith<$Res> get schedule;

}
/// @nodoc
class _$MealPlanProfileCopyWithImpl<$Res>
    implements $MealPlanProfileCopyWith<$Res> {
  _$MealPlanProfileCopyWithImpl(this._self, this._then);

  final MealPlanProfile _self;
  final $Res Function(MealPlanProfile) _then;

/// Create a copy of MealPlanProfile
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? completed = null,Object? completedAt = freezed,Object? mode = null,Object? biometrics = null,Object? targets = null,Object? schedule = null,}) {
  return _then(_self.copyWith(
completed: null == completed ? _self.completed : completed // ignore: cast_nullable_to_non_nullable
as bool,completedAt: freezed == completedAt ? _self.completedAt : completedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,mode: null == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as String,biometrics: null == biometrics ? _self.biometrics : biometrics // ignore: cast_nullable_to_non_nullable
as BiometricsProfile,targets: null == targets ? _self.targets : targets // ignore: cast_nullable_to_non_nullable
as NutritionTargets,schedule: null == schedule ? _self.schedule : schedule // ignore: cast_nullable_to_non_nullable
as MealPlanSchedule,
  ));
}
/// Create a copy of MealPlanProfile
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BiometricsProfileCopyWith<$Res> get biometrics {
  
  return $BiometricsProfileCopyWith<$Res>(_self.biometrics, (value) {
    return _then(_self.copyWith(biometrics: value));
  });
}/// Create a copy of MealPlanProfile
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$NutritionTargetsCopyWith<$Res> get targets {
  
  return $NutritionTargetsCopyWith<$Res>(_self.targets, (value) {
    return _then(_self.copyWith(targets: value));
  });
}/// Create a copy of MealPlanProfile
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MealPlanScheduleCopyWith<$Res> get schedule {
  
  return $MealPlanScheduleCopyWith<$Res>(_self.schedule, (value) {
    return _then(_self.copyWith(schedule: value));
  });
}
}


/// Adds pattern-matching-related methods to [MealPlanProfile].
extension MealPlanProfilePatterns on MealPlanProfile {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MealPlanProfile value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MealPlanProfile() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MealPlanProfile value)  $default,){
final _that = this;
switch (_that) {
case _MealPlanProfile():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MealPlanProfile value)?  $default,){
final _that = this;
switch (_that) {
case _MealPlanProfile() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool completed,  DateTime? completedAt,  String mode,  BiometricsProfile biometrics,  NutritionTargets targets,  MealPlanSchedule schedule)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MealPlanProfile() when $default != null:
return $default(_that.completed,_that.completedAt,_that.mode,_that.biometrics,_that.targets,_that.schedule);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool completed,  DateTime? completedAt,  String mode,  BiometricsProfile biometrics,  NutritionTargets targets,  MealPlanSchedule schedule)  $default,) {final _that = this;
switch (_that) {
case _MealPlanProfile():
return $default(_that.completed,_that.completedAt,_that.mode,_that.biometrics,_that.targets,_that.schedule);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool completed,  DateTime? completedAt,  String mode,  BiometricsProfile biometrics,  NutritionTargets targets,  MealPlanSchedule schedule)?  $default,) {final _that = this;
switch (_that) {
case _MealPlanProfile() when $default != null:
return $default(_that.completed,_that.completedAt,_that.mode,_that.biometrics,_that.targets,_that.schedule);case _:
  return null;

}
}

}

/// @nodoc


class _MealPlanProfile extends MealPlanProfile {
  const _MealPlanProfile({this.completed = false, this.completedAt, this.mode = 'solo', this.biometrics = const BiometricsProfile(), this.targets = const NutritionTargets(), this.schedule = const MealPlanSchedule()}): super._();
  

@override@JsonKey() final  bool completed;
@override final  DateTime? completedAt;
@override@JsonKey() final  String mode;
@override@JsonKey() final  BiometricsProfile biometrics;
@override@JsonKey() final  NutritionTargets targets;
@override@JsonKey() final  MealPlanSchedule schedule;

/// Create a copy of MealPlanProfile
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MealPlanProfileCopyWith<_MealPlanProfile> get copyWith => __$MealPlanProfileCopyWithImpl<_MealPlanProfile>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _MealPlanProfile&&(identical(other.completed, completed) || other.completed == completed)&&(identical(other.completedAt, completedAt) || other.completedAt == completedAt)&&(identical(other.mode, mode) || other.mode == mode)&&(identical(other.biometrics, biometrics) || other.biometrics == biometrics)&&(identical(other.targets, targets) || other.targets == targets)&&(identical(other.schedule, schedule) || other.schedule == schedule));
}


@override
int get hashCode => Object.hash(runtimeType,completed,completedAt,mode,biometrics,targets,schedule);

@override
String toString() {
  return 'MealPlanProfile(completed: $completed, completedAt: $completedAt, mode: $mode, biometrics: $biometrics, targets: $targets, schedule: $schedule)';
}


}

/// @nodoc
abstract mixin class _$MealPlanProfileCopyWith<$Res> implements $MealPlanProfileCopyWith<$Res> {
  factory _$MealPlanProfileCopyWith(_MealPlanProfile value, $Res Function(_MealPlanProfile) _then) = __$MealPlanProfileCopyWithImpl;
@override @useResult
$Res call({
 bool completed, DateTime? completedAt, String mode, BiometricsProfile biometrics, NutritionTargets targets, MealPlanSchedule schedule
});


@override $BiometricsProfileCopyWith<$Res> get biometrics;@override $NutritionTargetsCopyWith<$Res> get targets;@override $MealPlanScheduleCopyWith<$Res> get schedule;

}
/// @nodoc
class __$MealPlanProfileCopyWithImpl<$Res>
    implements _$MealPlanProfileCopyWith<$Res> {
  __$MealPlanProfileCopyWithImpl(this._self, this._then);

  final _MealPlanProfile _self;
  final $Res Function(_MealPlanProfile) _then;

/// Create a copy of MealPlanProfile
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? completed = null,Object? completedAt = freezed,Object? mode = null,Object? biometrics = null,Object? targets = null,Object? schedule = null,}) {
  return _then(_MealPlanProfile(
completed: null == completed ? _self.completed : completed // ignore: cast_nullable_to_non_nullable
as bool,completedAt: freezed == completedAt ? _self.completedAt : completedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,mode: null == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as String,biometrics: null == biometrics ? _self.biometrics : biometrics // ignore: cast_nullable_to_non_nullable
as BiometricsProfile,targets: null == targets ? _self.targets : targets // ignore: cast_nullable_to_non_nullable
as NutritionTargets,schedule: null == schedule ? _self.schedule : schedule // ignore: cast_nullable_to_non_nullable
as MealPlanSchedule,
  ));
}

/// Create a copy of MealPlanProfile
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BiometricsProfileCopyWith<$Res> get biometrics {
  
  return $BiometricsProfileCopyWith<$Res>(_self.biometrics, (value) {
    return _then(_self.copyWith(biometrics: value));
  });
}/// Create a copy of MealPlanProfile
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$NutritionTargetsCopyWith<$Res> get targets {
  
  return $NutritionTargetsCopyWith<$Res>(_self.targets, (value) {
    return _then(_self.copyWith(targets: value));
  });
}/// Create a copy of MealPlanProfile
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MealPlanScheduleCopyWith<$Res> get schedule {
  
  return $MealPlanScheduleCopyWith<$Res>(_self.schedule, (value) {
    return _then(_self.copyWith(schedule: value));
  });
}
}

// dart format on
