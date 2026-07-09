package com.qdoner.datarecept.resolver.equipment.agreements.HJ212.format.hbt212.core.validator.clazz;

import com.qdoner.datarecept.resolver.equipment.agreements.HJ212.format.hbt212.exception.T212FormatException;

import javax.validation.ConstraintValidator;
import javax.validation.ConstraintValidatorContext;
import javax.validation.ConstraintViolation;
import java.lang.annotation.Annotation;
import java.util.*;
import java.util.function.BiConsumer;
import java.util.function.BinaryOperator;
import java.util.function.Function;
import java.util.function.Supplier;
import java.util.stream.Collector;
import java.util.stream.Collectors;

/**
 * Created by xiaoyao9184 on 2018/1/10.
 */
public abstract class FieldValidator<A extends Annotation,V,AF extends Annotation,FV>
        implements ConstraintValidator<A, V> {

    protected String field;
    private AF af;
    private ConstraintValidator<AF,FV> constraintValidator;

    public FieldValidator(ConstraintValidator<AF,FV> constraintValidator){
        this.constraintValidator = constraintValidator;
    }

    @Override
    public void initialize(A a) {
        this.field = getField(a);
        this.af = getAnnotation(a);
        constraintValidator.initialize(af);
    }

    @Override
    public boolean isValid(V value, ConstraintValidatorContext constraintValidatorContext) {
        FV fv = getFieldValue(value,field);
        boolean result = constraintValidator.isValid(fv,constraintValidatorContext);
        if(!result){
            constraintValidatorContext.disableDefaultConstraintViolation();
            constraintValidatorContext
                    .buildConstraintViolationWithTemplate(getFieldMessage(af))
                    .addPropertyNode(field).addConstraintViolation();
        }
        return result;
    }

    public abstract String getField(A a);
    public abstract AF getAnnotation(A a);
    public abstract FV getFieldValue(V value,String field);
    public abstract String getFieldMessage(AF value);

	public static void create_format_exception(Set<? extends ConstraintViolation<?>> constraintViolationSet, Object result) throws T212FormatException {
        Map<String, StringJoiner> typePropertyJoiners = new LinkedHashMap<>();
        for (ConstraintViolation<?> violation : constraintViolationSet) {
            typePropertyJoiners
                    .computeIfAbsent(violation.getMessage(), key -> new StringJoiner(",", "", ""))
                    .add("'" + violation.getPropertyPath() + "'");
        }
        Map<String, String> typePropertys = new LinkedHashMap<>();
        typePropertyJoiners.forEach((key, value) -> typePropertys.put(key, value.toString()));
        String msg = typePropertys.entrySet()
                .stream()
                .map(kv -> "\t"
                        + kv.getKey()
                        + " -> "
                        + kv.getValue())
                .collect(Collectors.joining("\n"));
        throw new T212FormatException("Validate error\n" + msg)
                .withResult(result);
    }

	public static void create_format_exception2(Set<? extends ConstraintViolation<?>> constraintViolationSet) throws T212FormatException {
        Map<String, StringJoiner> typePropertyJoiners = new LinkedHashMap<>();
        for (ConstraintViolation<?> violation : constraintViolationSet) {
            typePropertyJoiners
                    .computeIfAbsent(violation.getMessage(), key -> new StringJoiner(",", "", ""))
                    .add("'" + violation.getPropertyPath() + "'");
        }
        Map<String, String> typePropertys = new LinkedHashMap<>();
        typePropertyJoiners.forEach((key, value) -> typePropertys.put(key, value.toString()));

        String msg = typePropertys.entrySet()
                .stream()
                .map(kv -> "\t"
                        + kv.getKey()
                        + " -> "
                        + kv.getValue())
                .collect(Collectors.joining("\n"));
        throw new T212FormatException("Validate error\n" + msg);
    }
}
